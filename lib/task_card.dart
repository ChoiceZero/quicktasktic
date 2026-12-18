import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'theme.dart';

/// One task as a card. The bottom stripe names its kind (red YouTube, blue
/// link, quiet grey note) so links stand out at a glance.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onTap,
    required this.onEdit,
    this.onDelete,
    this.dragHandle,
    this.groupLabel,
  });

  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;
  final Widget? dragHandle;
  final String? groupLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    final accent = p.accentFor(task.kind);
    final done = task.done;
    final day = task.day;
    final overdue = !done && day != null && dateOnly(day).isBefore(dateOnly(DateTime.now()));

    final meta = <Widget>[
      if (day != null) _Meta(icon: Icons.event_outlined, label: dayLabel(day), color: overdue ? p.negative : p.muted),
      if (groupLabel != null) _Meta(icon: Icons.folder_outlined, label: groupLabel!, color: p.muted),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: light && !done ? const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))] : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: done
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.hairline),
                )
              : p.cardDecoration(),
          child: InkWell(
            onTap: onTap,
            hoverColor: p.hairline,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: done ? 'Marcar como pendiente' : 'Completar',
                        onPressed: onToggle,
                        icon: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? brand : p.muted, size: 20),
                      ),
                      _KindIcon(kind: task.kind, accent: accent, muted: done ? p.muted : null),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                                color: done ? p.secondary : p.text,
                                decoration: done ? TextDecoration.lineThrough : null,
                                decorationColor: p.muted,
                              ),
                            ),
                            if (task.url != null)
                              Text(
                                task.url!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: mono, fontSize: 12, height: 1.6, color: done ? p.muted : accent),
                              )
                            else if (task.note.isNotEmpty)
                              Text(
                                task.note.split('\n').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, height: 1.5, color: p.secondary),
                              ),
                            if (meta.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Wrap(spacing: 12, runSpacing: 4, children: meta),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (done)
                        IconButton(tooltip: 'Desarchivar', onPressed: onToggle, icon: const Icon(Icons.unarchive_outlined))
                      else
                        IconButton(tooltip: 'Editar', onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
                      if (onDelete != null) IconButton(tooltip: 'Eliminar', onPressed: onDelete, icon: const Icon(Icons.close)),
                      ?dragHandle,
                    ],
                  ),
                ),
                if (!done) Container(height: 2, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.kind, required this.accent, this.muted});
  final LinkKind kind;
  final Color accent;

  /// Set on completed cards: the icon drops its colour.
  final Color? muted;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    child: Center(
      child: switch (kind) {
        LinkKind.youtube => Container(
          width: 28,
          height: 20,
          decoration: BoxDecoration(color: muted ?? accent, borderRadius: BorderRadius.circular(6)),
          child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 16),
        ),
        LinkKind.web => Icon(Icons.link, color: muted ?? accent, size: 20),
        LinkKind.none => Icon(Icons.notes, color: context.palette.muted, size: 20),
      },
    ),
  );
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 4),
      Text(
        label,
        style: TextStyle(fontFamily: mono, fontSize: 11, height: 1.4, color: color),
      ),
    ],
  );
}
