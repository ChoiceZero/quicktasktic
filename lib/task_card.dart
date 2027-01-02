import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'models.dart';
import 'theme.dart';

/// One task as a card. The bottom stripe names its kind (red YouTube, blue
/// link, green music, quiet grey note…) so links stand out at a glance.
/// Long notes fold to two lines; the chevron unfolds them.
class TaskCard extends StatefulWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onTap,
    this.onEdit,
    this.trashed = false,
    this.status,
    this.onDelete,
    this.onPlace,
    this.onSnooze,
    this.onTrash,
    this.dragHandle,
    this.groupLabel,
  });

  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  /// In the trash: [onToggle] restores and [onDelete] is for good.
  final bool trashed;

  /// Extra line for the section it is in (wake time, days until deletion).
  final (IconData, String)? status;

  /// Entries of the three-dot menu, after edit.
  final VoidCallback? onSnooze;
  final VoidCallback? onTrash;

  /// Tapping the highlighted location.
  final VoidCallback? onPlace;
  final Widget? dragHandle;
  final String? groupLabel;

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  var _open = false;
  var _leaving = false;

  /// Card actions stay compact so a title-only card is a short single row.
  static final _compactButton = IconButton.styleFrom(
    minimumSize: const Size(36, 36),
    fixedSize: const Size(36, 36),
    padding: EdgeInsets.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// Fade and shrink the card before it moves to the other list.
  Future<void> _toggle() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    await Future<void>.delayed(_leave);
    widget.onToggle();
    if (mounted) setState(() => _leaving = false);
  }

  static const _leave = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final TaskCard(:task, :onTap, :onEdit, :trashed, :status, :onDelete, :onPlace, :onSnooze, :onTrash, :dragHandle, :groupLabel) = widget;
    final p = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    final accent = p.accentFor(task.kind);
    final done = task.done || trashed;
    final day = task.day;
    final overdue = !done && day != null && dateOnly(day).isBefore(dateOnly(DateTime.now()));

    final meta = <Widget>[
      if (status != null) _Meta(icon: status.$1, label: status.$2, color: p.muted),
      if (day != null) _Meta(icon: Icons.event_outlined, label: dayLabel(day), color: overdue ? p.negative : p.muted),
      if (task.place != null) _Meta(icon: Icons.place_outlined, label: task.place!, color: done ? p.muted : p.accentFor(LinkKind.maps), onTap: onPlace),
      if (groupLabel != null) _Meta(icon: Icons.folder_outlined, label: groupLabel, color: p.muted, oneLine: true),
      if (task.optional)
        Text(
          tr('opcional', 'optional'),
          style: TextStyle(fontFamily: mono, fontSize: 11, height: 1.4, fontStyle: FontStyle.italic, color: p.muted),
        ),
    ];

    final card = DecoratedBox(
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
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    children: [
                      if (trashed)
                        const SizedBox(width: 36) // in line with the cards that have a check button
                      else
                        IconButton(
                          tooltip: done ? tr('Marcar como pendiente', 'Mark as pending') : tr('Completar', 'Complete'),
                          onPressed: _toggle,
                          style: _compactButton,
                          icon: Icon(Icons.check_rounded, color: done ? brand : p.muted, size: 20),
                        ),
                      _KindIcon(kind: task.kind, accent: accent, muted: done ? p.muted : null),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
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
                                ),
                                if (task.priority != null) _PriorityTag(level: task.priority!, muted: done),
                              ],
                            ),
                            if (task.url != null)
                              Text(
                                shownUrl(task.url!),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: mono, fontSize: 12, height: 1.6, color: done ? p.muted : accent),
                              ),
                            if (task.note.isNotEmpty)
                              _Note(
                                text: task.note,
                                open: _open,
                                onToggle: () => setState(() => _open = !_open),
                                style: TextStyle(fontSize: 13, height: 1.5, color: p.secondary),
                                link: TextStyle(color: done ? p.muted : p.accentFor(LinkKind.web)),
                              ),
                            if (task.progress > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(2),
                                        child: LinearProgressIndicator(
                                          value: task.progress / 100,
                                          minHeight: 4,
                                          // The grey of plain notes is too faint to read as a level.
                                          color: done
                                              ? p.muted
                                              : task.kind == LinkKind.none
                                              ? p.secondary
                                              : accent,
                                          backgroundColor: p.hairline,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${task.progress}%',
                                      style: TextStyle(fontFamily: mono, fontSize: 11, color: p.muted),
                                    ),
                                  ],
                                ),
                              ),
                            if (meta.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Wrap(
                                  runSpacing: 2,
                                  children: [
                                    // The bar travels with the text before it, so a wrapped line never starts with one.
                                    for (final (i, item) in meta.indexed)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(child: item),
                                          if (i < meta.length - 1)
                                            Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 6),
                                              child: Text(
                                                '|',
                                                style: TextStyle(fontFamily: mono, fontSize: 11, height: 1.4, color: p.muted),
                                              ),
                                            ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (trashed)
                        IconButton(
                          tooltip: tr('Restaurar', 'Restore'),
                          onPressed: _toggle,
                          style: _compactButton,
                          icon: const Icon(Icons.restore_from_trash_outlined),
                        )
                      else if (done)
                        IconButton(
                          tooltip: tr('Desarchivar', 'Unarchive'),
                          onPressed: _toggle,
                          style: _compactButton,
                          icon: const Icon(Icons.unarchive_outlined),
                        )
                      else
                        PopupMenuButton<VoidCallback>(
                          tooltip: tr('Más', 'More'),
                          position: PopupMenuPosition.under,
                          icon: const Icon(Icons.more_horiz),
                          style: _compactButton,
                          onSelected: (action) => action(),
                          itemBuilder: (_) => [
                            if (onEdit != null)
                              PopupMenuItem(
                                value: onEdit,
                                child: ListTile(leading: const Icon(Icons.edit_outlined), title: Text(tr('Editar', 'Edit'))),
                              ),
                            if (onSnooze != null)
                              PopupMenuItem(
                                value: onSnooze,
                                child: ListTile(leading: const Icon(Icons.snooze), title: Text(tr('Posponer', 'Snooze'))),
                              ),
                            if (onTrash != null)
                              PopupMenuItem(
                                value: onTrash,
                                child: ListTile(leading: const Icon(Icons.delete_outline), title: Text(tr('Mover a la papelera', 'Move to trash'))),
                              ),
                          ],
                        ),
                      if (onDelete != null)
                        IconButton(
                          tooltip: trashed ? tr('Eliminar para siempre', 'Delete for good') : tr('Eliminar', 'Delete'),
                          onPressed: onDelete,
                          style: _compactButton,
                          icon: Icon(trashed ? Icons.delete_forever_outlined : Icons.close),
                        ),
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
    // Already on its way out: deleting it now would be undone by the move that is about to happen.
    return IgnorePointer(
      ignoring: _leaving,
      child: AnimatedOpacity(
        opacity: _leaving ? 0 : 1,
        duration: _leave,
        curve: ease,
        child: AnimatedScale(scale: _leaving ? .96 : 1, duration: _leave, curve: ease, child: card),
      ),
    );
  }
}

class _PriorityTag extends StatelessWidget {
  const _PriorityTag({required this.level, required this.muted});
  final Priority level;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = muted
        ? p.muted
        : switch (level) {
            Priority.low => p.link,
            Priority.mid => p.accentFor(LinkKind.doc),
            Priority.high => p.negative,
          };
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(4)),
      child: Text(
        priorityLabel(level),
        style: TextStyle(fontFamily: mono, fontSize: 11, height: 1.4, color: color),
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
  Widget build(BuildContext context) => Tooltip(
    message: kindLabel(kind),
    child: SizedBox(
      width: 28,
      child: Center(
        child: switch (kind) {
          LinkKind.youtube => Container(
            width: 28,
            height: 20,
            decoration: BoxDecoration(color: muted ?? accent, borderRadius: BorderRadius.circular(6)),
            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 16),
          ),
          LinkKind.none => Icon(Icons.notes, color: context.palette.muted, size: 20),
          _ => Icon(kindIcon(kind), color: muted ?? accent, size: 20),
        },
      ),
    ),
  );
}

/// Note text folded to [_lines] lines, with a chevron only when it does not fit.
class _Note extends StatelessWidget {
  const _Note({required this.text, required this.open, required this.onToggle, required this.style, required this.link});
  final String text;
  final bool open;
  final VoidCallback onToggle;
  final TextStyle style;
  final TextStyle link;

  static const _lines = 2;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final tp = TextPainter(
        // With the inherited font, or it measures a different one from the text on screen.
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
        maxLines: _lines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: box.maxWidth);
      final long = tp.didExceedMaxLines;
      tp.dispose();
      final body = AnimatedSize(
        duration: quick,
        curve: ease,
        alignment: Alignment.topCenter,
        child: Text.rich(highlightLinks(text, style, link), maxLines: open || !long ? null : _lines, overflow: open || !long ? null : TextOverflow.ellipsis),
      );
      if (!long) return body;
      final p = context.palette;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body,
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(open ? tr('Ver menos', 'Show less') : tr('Ver más', 'Show more'), style: TextStyle(fontSize: 12, color: p.muted)),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: quick,
                    curve: ease,
                    child: Icon(Icons.expand_more_rounded, size: 16, color: p.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label, required this.color, this.onTap, this.oneLine = false});
  final bool oneLine;
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: oneLine ? 1 : null,
            overflow: oneLine ? TextOverflow.ellipsis : null,
            style: TextStyle(fontFamily: mono, fontSize: 11, height: 1.4, color: color),
          ),
        ),
      ],
    ),
  );
}
