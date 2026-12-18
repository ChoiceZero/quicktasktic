import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'theme.dart';

/// One task as a card: kind icon, title, link, day, and a coloured bottom bar
/// (red YouTube, blue link, neutral note) so links stand out at a glance.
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
    final theme = Theme.of(context);
    final accent = p.accentFor(task.kind);
    final done = task.done;
    final day = task.day;
    final overdue = !done && day != null && dateOnly(day).isBefore(dateOnly(DateTime.now()));

    final subtitle = <Widget>[
      if (task.url != null)
        Text(
          task.url!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: accent, fontStyle: FontStyle.italic, fontSize: 13, decoration: TextDecoration.underline, decorationColor: accent.withValues(alpha: .5)),
        )
      else if (task.note.isNotEmpty)
        Text(task.note.split('\n').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13)),
      if (day != null || groupLabel != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 6, runSpacing: 4, children: [
            if (day != null) _Chip(icon: Icons.event, label: dayLabel(day), color: overdue ? youtubeRed : p.muted),
            if (groupLabel != null) _Chip(icon: Icons.folder_outlined, label: groupLabel!, color: p.muted),
          ]),
        ),
    ];

    return Opacity(
      opacity: done ? .62 : 1,
      child: Material(
        color: p.card,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        elevation: theme.brightness == Brightness.light ? 1 : 0,
        shadowColor: Colors.black26,
        child: InkWell(
          onTap: onTap,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 8, 10),
              child: Row(children: [
                IconButton(
                  tooltip: done ? 'Marcar como pendiente' : 'Completar',
                  onPressed: onToggle,
                  icon: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? brand : p.muted, size: 26),
                ),
                _KindIcon(kind: task.kind, accent: accent),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    ...subtitle,
                  ]),
                ),
                const SizedBox(width: 8),
                if (done)
                  _SquareButton(icon: Icons.unarchive_outlined, tooltip: 'Desarchivar', onPressed: onToggle)
                else
                  _SquareButton(icon: Icons.edit_outlined, tooltip: 'Editar', onPressed: onEdit),
                if (onDelete != null) ...[
                  const SizedBox(width: 8),
                  _SquareButton(icon: Icons.close, tooltip: 'Eliminar', onPressed: onDelete!),
                ],
                ?dragHandle,
              ]),
            ),
            Container(height: 4, color: done ? p.button : accent),
          ]),
        ),
      ),
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.kind, required this.accent});
  final LinkKind kind;
  final Color accent;

  @override
  Widget build(BuildContext context) => switch (kind) {
        LinkKind.youtube => Container(
            width: 40,
            height: 28,
            decoration: BoxDecoration(color: youtubeRed, borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
          ),
        LinkKind.web => SizedBox(width: 40, child: Icon(Icons.link_rounded, color: accent, size: 32)),
        LinkKind.none => SizedBox(width: 40, child: Icon(Icons.description_outlined, color: accent, size: 30)),
      };
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: context.palette.button,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          fixedSize: const Size(40, 40),
        ),
        icon: Icon(icon, size: 20),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
      ]);
}
