import 'dart:ffi' show Abi;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about_page.dart';
import 'dialogs.dart';
import 'models.dart';
import 'settings_page.dart';
import 'store.dart';
import 'task_card.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store, required this.version});
  final AppStore store;
  final String version;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppStore get store => widget.store;
  final _scaffold = GlobalKey<ScaffoldState>();
  final _input = TextEditingController();
  final _inputFocus = FocusNode();

  String get view {
    final v = store.lastView;
    if (v == agendaView || store.groupById(v) != null) return v!;
    return store.groups.isEmpty ? agendaView : store.groups.first.id;
  }

  void _select(String id) {
    store.lastView = id;
    store.changed();
    if (_scaffold.currentState?.isDrawerOpen ?? false) Navigator.pop(context);
  }

  void _snack(String text, {VoidCallback? undo}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(text),
        // Keep it inside the content area on desktop so it never covers the sidebar.
        width: MediaQuery.sizeOf(context).width >= 760 ? 460 : null,
        action: undo == null ? null : SnackBarAction(label: 'Deshacer', onPressed: undo),
      ));
  }

  // ---- group actions ----

  Future<void> _newGroup() async {
    final r = await editGroup(context);
    if (r == null) return;
    _select(store.addGroup(r.$1, r.$2).id);
  }

  Future<void> _editGroup(Group g) async {
    final r = await editGroup(context, group: g);
    if (r == null) return;
    g
      ..name = r.$1
      ..icon = r.$2;
    store.changed();
  }

  Future<void> _deleteGroup(Group g) async {
    final n = g.tasks.length + g.done.length;
    if (!await confirm(context, 'Eliminar «${g.name}»', 'Se eliminarán también sus $n tareas. No se puede deshacer.')) return;
    store.removeGroup(g);
  }

  // ---- task actions ----

  void _quickAdd(Group g) {
    if (_input.text.trim().isEmpty) return;
    store.addTask(g, Task.fromInput(_input.text));
    _input.clear();
    _inputFocus.requestFocus();
  }

  Future<void> _addDetailed(Group g) async {
    final t = _input.text.trim().isEmpty ? Task.create(title: '') : Task.fromInput(_input.text);
    if (await editTask(context, t, isNew: true)) {
      store.addTask(g, t);
      _input.clear();
    }
  }

  void _toggle(Group g, Task t) {
    if (t.done) {
      store.restore(g, t);
      _snack('Tarea desarchivada');
    } else {
      final i = g.tasks.indexOf(t);
      store.complete(g, t);
      _snack('Completada: ${t.title}', undo: () => store.restore(g, t, at: i));
    }
  }

  Future<bool> _confirmDelete(Task t) async =>
      !store.confirmDelete || await confirm(context, 'Eliminar tarea', '«${t.title}» se eliminará.');

  void _delete(Group g, Task t) {
    final undo = store.removeTask(g, t);
    _snack('Tarea eliminada', undo: undo);
  }

  Future<void> _edit(Task t) async {
    if (await editTask(context, t)) store.changed();
  }

  Future<void> _tap(Task t) async {
    if (t.url == null || !store.openLinksOnTap) return _edit(t);
    final ok = await launchUrl(Uri.parse(t.url!), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) _snack('No se pudo abrir el enlace');
  }

  // ---- layout ----

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = context.palette;
        final wide = MediaQuery.sizeOf(context).width >= 760;
        final group = store.groupById(view);
        final sidebar = _Sidebar(
          store: store,
          view: view,
          version: widget.version,
          dense: wide,
          onSelect: _select,
          onAddGroup: _newGroup,
        );
        final title = group?.name ?? 'Agenda';
        final menu = group == null ? null : _groupMenu(group);
        final content = store.groups.isEmpty
            ? _EmptyState(onCreate: _newGroup)
            : group == null
                ? _agenda(wide)
                : _groupView(group, wide);

        if (wide) {
          return Scaffold(
            key: _scaffold,
            body: Row(children: [
              Container(
                width: 264,
                decoration: BoxDecoration(border: Border(right: BorderSide(color: p.hairline))),
                child: sidebar,
              ),
              Expanded(
                child: SafeArea(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: Column(children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(32, 28, 24, 0),
                          child: SizedBox(
                            height: 40,
                            child: Row(children: [
                              Expanded(child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.2))),
                              ?menu,
                            ]),
                          ),
                        ),
                        Expanded(child: content),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
          );
        }
        return Scaffold(
          key: _scaffold,
          appBar: AppBar(title: Text(title), actions: [?menu, const SizedBox(width: 4)]),
          drawer: Drawer(child: sidebar),
          body: content,
        );
      },
    );
  }

  Widget _groupMenu(Group g) => PopupMenuButton<String>(
        tooltip: 'Opciones del grupo',
        icon: const Icon(Icons.more_horiz),
        position: PopupMenuPosition.under,
        onSelected: (v) => v == 'edit' ? _editGroup(g) : _deleteGroup(g),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Editar grupo'))),
          PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Eliminar grupo'))),
        ],
      );

  EdgeInsets _pad(bool wide) => EdgeInsets.symmetric(horizontal: wide ? 32 : 16);

  Widget _groupView(Group g, bool wide) {
    return CustomScrollView(slivers: [
      SliverPadding(
        padding: _pad(wide).copyWith(top: wide ? 20 : 8, bottom: 16),
        sliver: SliverToBoxAdapter(child: _addBar(g)),
      ),
      SliverPadding(
        padding: _pad(wide),
        sliver: SliverReorderableList(
          itemCount: g.tasks.length,
          onReorderItem: (a, b) => store.reorderTasks(g, a, b),
          proxyDecorator: (child, _, _) => Material(
            color: Colors.transparent,
            elevation: 6,
            shadowColor: Colors.black38,
            borderRadius: BorderRadius.circular(12),
            child: child,
          ),
          itemBuilder: (_, i) => _taskItem(g, g.tasks[i], wide, index: i),
        ),
      ),
      if (g.tasks.isEmpty)
        const SliverToBoxAdapter(
          child: _Quiet(icon: Icons.task_alt, title: 'Nada pendiente', body: 'Escribe arriba para añadir una tarea'),
        ),
      if (g.done.isNotEmpty) ...[
        SliverPadding(
          padding: _pad(wide).copyWith(top: 16),
          sliver: SliverToBoxAdapter(
            child: _CompletedHeader(
              count: g.done.length,
              expanded: store.showCompleted,
              onTap: () {
                store.showCompleted = !store.showCompleted;
                store.changed();
              },
            ),
          ),
        ),
        if (store.showCompleted)
          SliverPadding(
            padding: _pad(wide).copyWith(top: 8),
            sliver: SliverList.builder(itemCount: g.done.length, itemBuilder: (_, i) => _taskItem(g, g.done[i], wide)),
          ),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 48)),
    ]);
  }

  Widget _addBar(Group g) {
    final p = context.palette;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Row(children: [
        IconButton(
          tooltip: 'Nueva tarea con detalles',
          onPressed: () => _addDetailed(g),
          icon: const Icon(Icons.add, size: 20),
        ),
        Expanded(
          child: TextField(
            controller: _input,
            focusNode: _inputFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _quickAdd(g),
            style: const TextStyle(fontSize: 15),
            decoration: const InputDecoration(
              hintText: 'Añadir tarea o pegar un enlace',
              filled: false,
              border: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        ListenableBuilder(
          listenable: _input,
          builder: (_, _) => _input.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(tooltip: 'Borrar', onPressed: _input.clear, icon: const Icon(Icons.close)),
        ),
      ]),
    );
  }

  Widget _taskItem(Group g, Task t, bool wide, {int? index, bool showGroup = false}) {
    final p = context.palette;
    Widget card = TaskCard(
      task: t,
      groupLabel: showGroup ? g.name : null,
      onToggle: () => _toggle(g, t),
      onTap: () => _tap(t),
      onEdit: () => _edit(t),
      onDelete: wide
          ? () async {
              if (await _confirmDelete(t)) _delete(g, t);
            }
          : null,
      dragHandle: wide && index != null
          ? ReorderableDragStartListener(
              index: index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Icon(Icons.drag_indicator, color: p.muted),
                ),
              ),
            )
          : null,
    );
    card = Dismissible(
      key: ValueKey('swipe-${t.id}'),
      background: _SwipeBg(icon: t.done ? Icons.unarchive_outlined : Icons.check, color: brand, left: true),
      secondaryBackground: _SwipeBg(icon: Icons.delete_outline, color: p.negative, left: false),
      confirmDismiss: (dir) async => dir == DismissDirection.startToEnd || await _confirmDelete(t),
      onDismissed: (dir) => dir == DismissDirection.startToEnd ? _toggle(g, t) : _delete(g, t),
      child: card,
    );
    if (!wide && index != null) card = ReorderableDelayedDragStartListener(index: index, child: card);
    return Padding(key: ValueKey(t.id), padding: const EdgeInsets.only(bottom: 8), child: card);
  }

  Widget _agenda(bool wide) {
    final p = context.palette;
    final items = store.agenda();
    if (items.isEmpty) {
      return const Center(
        child: _Quiet(icon: Icons.event_available_outlined, title: 'Sin tareas con día', body: 'Edita una tarea y pulsa «Asignar a un día»'),
      );
    }
    final today = dateOnly(DateTime.now());
    String header(DateTime d) => dateOnly(d).isBefore(today) ? 'Atrasadas' : dayLabel(d);
    final children = <Widget>[];
    String? last;
    for (final (g, t) in items) {
      final h = header(t.day!);
      if (h != last) {
        children.add(Padding(
          padding: EdgeInsets.only(top: last == null ? 0 : 16, bottom: 8, left: 4),
          child: Text(h, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: h == 'Atrasadas' ? p.negative : p.secondary)),
        ));
        last = h;
      }
      children.add(_taskItem(g, t, wide, showGroup: true));
    }
    return ListView(padding: _pad(wide).copyWith(top: wide ? 20 : 8, bottom: 48), children: children);
  }
}

class _SwipeBg extends StatelessWidget {
  const _SwipeBg({required this.icon, required this.color, required this.left});
  final IconData icon;
  final Color color;
  final bool left;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        alignment: left ? Alignment.centerLeft : Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Icon(icon, color: Colors.white, size: 20),
      );
}

/// Quiet empty state: small muted icon, title, one hint line.
class _Quiet extends StatelessWidget {
  const _Quiet({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 24, color: p.muted),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        Text(body, style: TextStyle(fontSize: 13, color: p.secondary), textAlign: TextAlign.center),
      ]),
    );
  }
}

class _CompletedHeader extends StatelessWidget {
  const _CompletedHeader({required this.count, required this.expanded, required this.onTap});
  final int count;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      hoverColor: p.hairline,
      child: SizedBox(
        height: 36,
        child: Row(children: [
          const SizedBox(width: 4),
          AnimatedRotation(
            turns: expanded ? 0 : -.25,
            duration: quick,
            curve: ease,
            child: Icon(Icons.expand_more, color: p.muted),
          ),
          const SizedBox(width: 8),
          Text('Completadas', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: p.secondary)),
          const SizedBox(width: 8),
          Text('$count', style: TextStyle(fontSize: 13, color: p.muted, fontFeatures: tabular)),
          const SizedBox(width: 12),
          const Expanded(child: Divider()),
        ]),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const _Quiet(icon: Icons.folder_outlined, title: 'Sin grupos', body: 'Un grupo reúne tareas de un mismo tema, como «Cumpleaños»'),
          FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.add, size: 18), label: const Text('Nuevo grupo')),
        ]),
      );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.store,
    required this.view,
    required this.version,
    required this.dense,
    required this.onSelect,
    required this.onAddGroup,
  });
  final AppStore store;
  final String view;
  final String version;

  /// Desktop rows are 36 tall; touch (drawer) rows 44.
  final bool dense;
  final ValueChanged<String> onSelect;
  final VoidCallback onAddGroup;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final due = store.dueTodayCount;
    return ColoredBox(
      color: p.sidebar,
      child: SafeArea(
        right: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Row(children: [
              AppLogo(size: 28),
              SizedBox(width: 12),
              Flexible(child: Text('Quicktasktic', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            ]),
          ),
          _NavTile(
            icon: Icons.calendar_today_outlined,
            label: 'Agenda',
            count: due > 0 ? due : null,
            countIsDue: true,
            dense: dense,
            selected: view == agendaView,
            onTap: () => onSelect(agendaView),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 12, 4),
            child: Row(children: [
              Expanded(child: Text('Grupos', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.muted))),
              SizedBox.square(
                dimension: 28,
                child: IconButton(
                  tooltip: 'Nuevo grupo',
                  onPressed: onAddGroup,
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.add, size: 18),
                ),
              ),
            ]),
          ),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              itemCount: store.groups.length,
              onReorderItem: store.reorderGroups,
              proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
              itemBuilder: (_, i) {
                final g = store.groups[i];
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(g.id),
                  index: i,
                  child: _NavTile(
                    icon: groupIcon(g.icon),
                    label: g.name,
                    count: g.tasks.isEmpty ? null : g.tasks.length,
                    dense: dense,
                    selected: view == g.id,
                    onTap: () => onSelect(g.id),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
            child: Row(children: [
              Expanded(
                child: Text(
                  'v$version · ${Abi.current().toString().replaceFirst('_', ' ')}',
                  style: TextStyle(color: p.muted, fontSize: 12, fontFeatures: tabular),
                ),
              ),
              IconButton(
                tooltip: 'Acerca de',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(version: version))),
                icon: const Icon(Icons.info_outline),
              ),
              IconButton(
                tooltip: 'Configuración',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsPage(store: store, version: version))),
                icon: const Icon(Icons.settings_outlined),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.dense,
    required this.onTap,
    this.count,
    this.countIsDue = false,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final bool dense;
  final VoidCallback onTap;
  final int? count;

  /// Due-today count: the one number in the sidebar that gets the accent.
  final bool countIsDue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      child: Material(
        color: selected ? p.raised : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: p.hairline,
          child: SizedBox(
            height: dense ? 36 : 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                Icon(icon, size: 18, color: selected ? brand : p.secondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: selected ? p.text : p.secondary),
                  ),
                ),
                if (count != null)
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: countIsDue ? FontWeight.w600 : FontWeight.w400,
                      color: countIsDue ? brand : p.muted,
                      fontFeatures: tabular,
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app mark, same as the launcher icon: rose tile with a check.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(size * .25)),
        child: Icon(Icons.check_rounded, color: Colors.white, size: size * .66),
      );
}
