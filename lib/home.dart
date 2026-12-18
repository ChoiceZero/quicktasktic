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
      ..emoji = r.$2;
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
        final wide = MediaQuery.sizeOf(context).width >= 760;
        final group = store.groupById(view);
        final sidebar = _Sidebar(
          store: store,
          view: view,
          version: widget.version,
          onSelect: _select,
          onAddGroup: _newGroup,
        );
        final title = group == null ? 'Agenda' : '${group.emoji.isEmpty ? '' : '${group.emoji}  '}${group.name}';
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
              SizedBox(width: 280, child: sidebar),
              Expanded(
                child: SafeArea(
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(32, 24, 24, 0),
                      child: Row(children: [
                        Expanded(child: Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
                        ?menu,
                      ]),
                    ),
                    Expanded(child: content),
                  ]),
                ),
              ),
            ]),
          );
        }
        return Scaffold(
          key: _scaffold,
          appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), actions: [?menu]),
          drawer: Drawer(backgroundColor: context.palette.sidebar, child: sidebar),
          body: content,
        );
      },
    );
  }

  Widget _groupMenu(Group g) => PopupMenuButton<String>(
        tooltip: 'Opciones del grupo',
        onSelected: (v) => v == 'edit' ? _editGroup(g) : _deleteGroup(g),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Editar grupo'))),
          PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Eliminar grupo'))),
        ],
      );

  EdgeInsets _pad(bool wide) => EdgeInsets.symmetric(horizontal: wide ? 32 : 12);

  Widget _groupView(Group g, bool wide) {
    final p = context.palette;
    return CustomScrollView(slivers: [
      SliverPadding(
        padding: _pad(wide).copyWith(top: wide ? 16 : 8, bottom: 16),
        sliver: SliverToBoxAdapter(child: _addBar(g)),
      ),
      SliverPadding(
        padding: _pad(wide),
        sliver: SliverReorderableList(
          itemCount: g.tasks.length,
          onReorderItem: (a, b) => store.reorderTasks(g, a, b),
          proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: 8, borderRadius: BorderRadius.circular(10), child: child),
          itemBuilder: (_, i) => _taskItem(g, g.tasks[i], wide, index: i),
        ),
      ),
      if (g.tasks.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(children: [
              Icon(Icons.task_alt, size: 48, color: p.muted),
              const SizedBox(height: 8),
              Text('Nada pendiente', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      if (g.done.isNotEmpty) ...[
        SliverPadding(
          padding: _pad(wide).copyWith(top: 8),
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
            padding: _pad(wide),
            sliver: SliverList.builder(itemCount: g.done.length, itemBuilder: (_, i) => _taskItem(g, g.done[i], wide)),
          ),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 32)),
    ]);
  }

  Widget _addBar(Group g) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        IconButton.filled(
          tooltip: 'Nueva tarea con detalles',
          onPressed: () => _addDetailed(g),
          style: IconButton.styleFrom(
            backgroundColor: p.button,
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            fixedSize: const Size(44, 44),
          ),
          icon: const Icon(Icons.add, size: 28),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _input,
            focusNode: _inputFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _quickAdd(g),
            decoration: InputDecoration(
              hintText: 'Escribe una tarea o pega un enlace…',
              hintStyle: TextStyle(color: p.muted),
              filled: false,
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        ListenableBuilder(
          listenable: _input,
          builder: (_, _) => _input.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(tooltip: 'Borrar', onPressed: _input.clear, icon: const Icon(Icons.close, size: 26)),
        ),
      ]),
    );
  }

  Widget _taskItem(Group g, Task t, bool wide, {int? index, bool showGroup = false}) {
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
              child: const MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Padding(padding: EdgeInsets.only(left: 12), child: Icon(Icons.drag_handle, size: 30)),
              ),
            )
          : null,
    );
    card = Dismissible(
      key: ValueKey('swipe-${t.id}'),
      background: _SwipeBg(icon: t.done ? Icons.unarchive_outlined : Icons.check, color: brand, left: true),
      secondaryBackground: const _SwipeBg(icon: Icons.delete_outline, color: Color(0xFF8B1A1A), left: false),
      confirmDismiss: (dir) async => dir == DismissDirection.startToEnd || await _confirmDelete(t),
      onDismissed: (dir) => dir == DismissDirection.startToEnd ? _toggle(g, t) : _delete(g, t),
      child: card,
    );
    if (!wide && index != null) card = ReorderableDelayedDragStartListener(index: index, child: card);
    return Padding(key: ValueKey(t.id), padding: const EdgeInsets.only(bottom: 12), child: card);
  }

  Widget _agenda(bool wide) {
    final p = context.palette;
    final items = store.agenda();
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.event_available, size: 56, color: p.muted),
            const SizedBox(height: 12),
            Text('Sin tareas con día asignado', style: TextStyle(color: p.muted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Edita una tarea y pulsa «Asignar a un día».', style: TextStyle(color: p.muted), textAlign: TextAlign.center),
          ]),
        ),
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
          padding: const EdgeInsets.only(top: 12, bottom: 10, left: 4),
          child: Text(h.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 13, color: h == 'Atrasadas' ? youtubeRed : p.muted)),
        ));
        last = h;
      }
      children.add(_taskItem(g, t, wide, showGroup: true));
    }
    return ListView(padding: _pad(wide).copyWith(top: 8, bottom: 32), children: children);
  }
}

class _SwipeBg extends StatelessWidget {
  const _SwipeBg({required this.icon, required this.color, required this.left});
  final IconData icon;
  final Color color;
  final bool left;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
        alignment: left ? Alignment.centerLeft : Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Icon(icon, color: Colors.white),
      );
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
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(children: [
          AnimatedRotation(
            turns: expanded ? 0 : -.25,
            duration: const Duration(milliseconds: 150),
            child: Icon(Icons.expand_more, color: p.muted),
          ),
          const SizedBox(width: 6),
          Text('COMPLETADAS', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 13, color: p.muted)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(color: p.button, borderRadius: BorderRadius.circular(20)),
            child: Text('$count', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Divider(color: p.button)),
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
          Icon(Icons.dashboard_customize_outlined, size: 56, color: context.palette.muted),
          const SizedBox(height: 12),
          const Text('Crea tu primer grupo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.add), label: const Text('Nuevo grupo')),
        ]),
      );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.store, required this.view, required this.version, required this.onSelect, required this.onAddGroup});
  final AppStore store;
  final String view;
  final String version;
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
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
            child: Row(children: [
              const AppLogo(size: 34),
              const SizedBox(width: 12),
              const Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('QUICKTASKTIC', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                ),
              ),
            ]),
          ),
          _NavTile(
            leading: const Icon(Icons.calendar_month_outlined, size: 22),
            label: 'Agenda',
            badge: due > 0 ? '$due' : null,
            badgeHot: true,
            selected: view == agendaView,
            onTap: () => onSelect(agendaView),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 12, 6),
            child: Row(children: [
              Expanded(child: Text('GRUPOS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: p.muted))),
              IconButton(tooltip: 'Nuevo grupo', onPressed: onAddGroup, icon: const Icon(Icons.add), visualDensity: VisualDensity.compact),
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
                    leading: g.emoji.isEmpty
                        ? const Icon(Icons.folder_outlined, size: 22)
                        : Text(g.emoji, style: const TextStyle(fontSize: 18)),
                    label: g.name,
                    badge: g.tasks.isEmpty ? null : '${g.tasks.length}',
                    selected: view == g.id,
                    onTap: () => onSelect(g.id),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 12),
            child: Row(children: [
              Expanded(
                child: Text(
                  'v$version · ${Abi.current().toString().replaceFirst('_', ' ')}',
                  style: TextStyle(color: p.muted, fontStyle: FontStyle.italic, fontSize: 13),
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
                icon: const Icon(Icons.settings, size: 26),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.leading, required this.label, required this.selected, required this.onTap, this.badge, this.badgeHot = false});
  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;
  final bool badgeHot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? p.card : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(border: Border(left: BorderSide(color: selected ? brand : Colors.transparent, width: 4))),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(children: [
              SizedBox(width: 28, child: Center(child: leading)),
              const SizedBox(width: 10),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(color: badgeHot ? brand : p.button, borderRadius: BorderRadius.circular(20)),
                  child: Text(badge!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: badgeHot ? Colors.white : null)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The app mark: rose rounded square with a check.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(size * .24)),
        child: Icon(Icons.done_all_rounded, color: Colors.white, size: size * .64),
      );
}
