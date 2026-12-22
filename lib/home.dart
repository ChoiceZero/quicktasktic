import 'dart:ffi' show Abi;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about_page.dart';
import 'backup.dart';
import 'dialogs.dart';
import 'l10n.dart';
import 'models.dart';
import 'settings_page.dart';
import 'setup_page.dart';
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
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  bool _sidebarOpen = true;

  /// Set with the bar's date and link buttons; applied to the next tasks added, then cleared.
  DateTime? _day;
  String? _link;

  @override
  void initState() {
    super.initState();
    // Fresh install: show the setup page once, over the seeded sample data.
    if (!store.setupDone) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // Marked done on show, so closing the app mid-setup never traps the user in it.
        store.setupDone = true;
        store.changed();
        Navigator.push(context, MaterialPageRoute(builder: (_) => SetupPage(store: store)));
      });
    }
  }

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
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          // Keep it inside the content area on desktop so it never covers the sidebar.
          width: MediaQuery.sizeOf(context).width >= 760 ? 460 : null,
          action: undo == null ? null : SnackBarAction(label: tr('Deshacer', 'Undo'), onPressed: undo),
        ),
      );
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
      ..color = r.$2;
    store.changed();
  }

  Future<void> _deleteGroup(Group g) async {
    final n = g.tasks.length + g.done.length;
    if (!await confirm(
      context,
      tr('Eliminar «${g.name}»', 'Delete "${g.name}"'),
      tr('Se eliminarán también sus $n tareas. No se puede deshacer.', 'Its $n tasks will be deleted too. This cannot be undone.'),
    )) {
      return;
    }
    store.removeGroup(g);
  }

  // ---- task actions ----

  void _quickAdd(Group g) {
    final tasks = Task.fromLines(_input.text);
    if (tasks.isEmpty) return;
    for (final t in tasks) {
      t.day ??= _day;
      t.url ??= normalizeUrl(_link);
    }
    setState(() => _day = _link = null);
    store.addTasks(g, tasks);
    if (tasks.length > 1) _snack(tr('${tasks.length} tareas añadidas', '${tasks.length} tasks added'));
    _input.clear();
    _inputFocus.requestFocus();
  }

  Future<void> _addDetailed(Group g) async {
    // The first line is the title; any further lines become the note.
    final lines = _input.text.trim().split(RegExp(r'\r?\n'));
    final t = lines.first.isEmpty ? Task.create(title: '') : Task.fromInput(lines.first);
    if (lines.length > 1) t.note = lines.skip(1).join('\n').trim();
    t.day ??= _day;
    t.url ??= normalizeUrl(_link);
    if (await editTask(context, t, isNew: true)) {
      store.addTask(g, t);
      _input.clear();
      setState(() => _day = _link = null);
    }
  }

  void _toggle(Group g, Task t) {
    if (t.done) {
      store.restore(g, t);
      _snack(tr('Tarea desarchivada', 'Task unarchived'));
    } else {
      final i = g.tasks.indexOf(t);
      store.complete(g, t);
      _snack(tr('Completada: ${t.title}', 'Completed: ${t.title}'), undo: () => store.restore(g, t, at: i));
    }
  }

  Future<bool> _confirmDelete(Task t) async =>
      !store.confirmDelete || await confirm(context, tr('Eliminar tarea', 'Delete task'), tr('«${t.title}» se eliminará.', '"${t.title}" will be deleted.'));

  void _delete(Group g, Task t) {
    final undo = store.removeTask(g, t);
    _snack(tr('Tarea eliminada', 'Task deleted'), undo: undo);
  }

  Future<void> _edit(Task t) async {
    if (await editTask(context, t)) store.changed();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _day ?? now, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 10));
    if (d != null) setState(() => _day = d);
  }

  Future<void> _pickLink() async {
    final v = await askLink(context, _link);
    if (v != null) setState(() => _link = v.isEmpty ? null : v);
  }

  Future<void> _openPlace(Task t) async {
    final ok = await launchUrl(
      Uri.https('www.openstreetmap.org', '/search', {'query': t.place!}),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (!ok && mounted) _snack(tr('No se pudo abrir el mapa', 'Could not open the map'));
  }

  Future<void> _tap(Task t) async {
    if (t.url == null || !store.openLinksOnTap) {
      await Clipboard.setData(ClipboardData(text: t.url ?? t.title));
      if (mounted) _snack(tr('Copiado', 'Copied'));
      return;
    }
    final ok = await launchUrl(Uri.parse(t.url!), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) _snack(tr('No se pudo abrir el enlace', 'Could not open the link'));
  }

  // ---- layout ----

  void _focusSearch() {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    if (wide && !_sidebarOpen) setState(() => _sidebarOpen = true);
    if (!wide) _scaffold.currentState?.openDrawer();
    WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([store, _search]),
      builder: (context, _) {
        final p = context.palette;
        final wide = MediaQuery.sizeOf(context).width >= 760;
        final query = _search.text.trim();
        final group = query.isEmpty ? store.groupById(view) : null;
        final sidebar = _Sidebar(
          store: store,
          view: query.isEmpty ? view : '',
          version: widget.version,
          dense: wide,
          search: _search,
          searchFocus: _searchFocus,
          onCollapse: wide ? () => setState(() => _sidebarOpen = false) : null,
          onSelect: (id) {
            _search.clear();
            _select(id);
          },
          onAddGroup: _newGroup,
        );
        final (crumbIcon, crumb, title, aside) = query.isNotEmpty
            ? (Icons.search, tr('Búsqueda', 'Search'), tr('Resultados', 'Results'), tr('«$query»', '"$query"'))
            : group != null
            ? (Icons.folder_outlined, tr('Grupos', 'Groups'), group.name, '${group.tasks.length}')
            : (Icons.calendar_today_outlined, tr('Agenda', 'Agenda'), tr('Agenda', 'Agenda'), monthYear(DateTime.now()));
        final menu = group == null ? null : _groupMenu(group);
        final content = query.isNotEmpty
            ? _results(query, wide)
            : store.groups.isEmpty
            ? _EmptyState(onCreate: _newGroup)
            : group == null
            ? _agenda(wide)
            : _groupView(group, wide);

        final Widget page;
        if (wide) {
          page = Scaffold(
            key: _scaffold,
            body: Row(
              children: [
                if (_sidebarOpen)
                  Container(
                    width: 256,
                    decoration: BoxDecoration(
                      border: Border(right: BorderSide(color: p.hairline)),
                    ),
                    child: sidebar,
                  ),
                Expanded(
                  child: SafeArea(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: 56,
                              child: Padding(
                                padding: EdgeInsets.only(left: _sidebarOpen ? 28 : 12, right: 20),
                                child: Row(
                                  children: [
                                    if (!_sidebarOpen) ...[
                                      IconButton(
                                        tooltip: tr('Mostrar barra lateral', 'Show sidebar'),
                                        onPressed: () => setState(() => _sidebarOpen = true),
                                        icon: const Icon(Icons.view_sidebar_outlined),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Icon(crumbIcon, size: 16, color: p.secondary),
                                    const SizedBox(width: 8),
                                    Text(crumb, style: TextStyle(fontSize: 13, color: p.secondary)),
                                    const Spacer(),
                                    ?menu,
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(32, 4, 32, 0),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: title),
                                    TextSpan(
                                      text: '  $aside',
                                      style: TextStyle(color: p.muted, fontFeatures: tabular),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 32, height: 1.2, letterSpacing: -0.6),
                              ),
                            ),
                            Expanded(child: content),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        } else {
          page = Scaffold(
            key: _scaffold,
            appBar: AppBar(
              title: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: title),
                    TextSpan(
                      text: '  $aside',
                      style: TextStyle(color: p.muted, fontWeight: FontWeight.w400, fontFeatures: tabular),
                    ),
                  ],
                ),
              ),
              actions: [?menu, const SizedBox(width: 4)],
            ),
            drawer: Drawer(width: 300, child: sidebar),
            body: content,
          );
        }
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyK, control: true): _focusSearch,
            const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _focusSearch,
          },
          child: Focus(autofocus: true, child: page),
        );
      },
    );
  }

  Widget _groupMenu(Group g) => PopupMenuButton<String>(
    tooltip: tr('Opciones del grupo', 'Group options'),
    icon: const Icon(Icons.more_horiz),
    position: PopupMenuPosition.under,
    onSelected: (v) => switch (v) {
      'edit' => _editGroup(g),
      'export' => exportData(context, store, only: g),
      _ => _deleteGroup(g),
    },
    itemBuilder: (_) => [
      PopupMenuItem(
        value: 'edit',
        child: ListTile(leading: const Icon(Icons.edit_outlined), title: Text(tr('Editar grupo', 'Edit group'))),
      ),
      PopupMenuItem(
        value: 'export',
        child: ListTile(leading: const Icon(Icons.upload_file_outlined), title: Text(tr('Exportar grupo', 'Export group'))),
      ),
      PopupMenuItem(
        value: 'delete',
        child: ListTile(leading: const Icon(Icons.delete_outline), title: Text(tr('Eliminar grupo', 'Delete group'))),
      ),
    ],
  );

  EdgeInsets _pad(bool wide) => EdgeInsets.symmetric(horizontal: wide ? 32 : 16);

  Widget _groupView(Group g, bool wide) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: _pad(wide).copyWith(top: wide ? 24 : 12, bottom: 16),
          sliver: SliverToBoxAdapter(child: _addBar(g)),
        ),
        SliverPadding(
          padding: _pad(wide),
          sliver: SliverReorderableList(
            itemCount: g.tasks.length,
            onReorderItem: (a, b) => store.reorderTasks(g, a, b),
            proxyDecorator: (child, _, _) =>
                Material(color: Colors.transparent, elevation: 8, shadowColor: Colors.black45, borderRadius: BorderRadius.circular(12), child: child),
            itemBuilder: (_, i) => _taskItem(g, g.tasks[i], wide, index: i),
          ),
        ),
        if (g.tasks.isEmpty)
          SliverToBoxAdapter(
            child: _Quiet(
              icon: Icons.task_alt,
              title: tr('Nada pendiente', 'Nothing pending'),
              body: tr('Escribe arriba para añadir una tarea', 'Type above to add a task'),
            ),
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
      ],
    );
  }

  Widget _addBar(Group g) {
    final p = context.palette;
    final chips = [
      if (_day != null) (Icons.event_outlined, dayLabel(_day!), () => setState(() => _day = null)),
      if (_link != null) (Icons.link, prettyUrl(normalizeUrl(_link)!), () => setState(() => _link = null)),
    ];
    final bar = Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: p.cardDecoration(radius: 10),
      child: Row(
        children: [
          IconButton(tooltip: tr('Nueva tarea con detalles', 'New task with details'), onPressed: () => _addDetailed(g), icon: const Icon(Icons.add)),
          Expanded(
            // Enter adds; Shift+Enter (or the soft keyboard's Enter) starts a new line,
            // and every line becomes its own task.
            child: Focus(
              onKeyEvent: (_, e) {
                final enter = e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter;
                if (!enter || HardwareKeyboard.instance.isShiftPressed) return KeyEventResult.ignored;
                if (e is KeyDownEvent) _quickAdd(g);
                return KeyEventResult.handled;
              },
              child: TextField(
                controller: _input,
                focusNode: _inputFocus,
                keyboardType: TextInputType.multiline,
                minLines: 1,
                maxLines: 5,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: tr('Añadir tarea o pegar un enlace', 'Add a task or paste a link'),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: tr('Asignar a un día', 'Assign to a day'),
            onPressed: _pickDay,
            icon: Icon(Icons.event_outlined, color: _day == null ? null : brand),
          ),
          IconButton(
            tooltip: tr('Añadir enlace', 'Add link'),
            onPressed: _pickLink,
            icon: Icon(Icons.link, color: _link == null ? null : brand),
          ),
          ListenableBuilder(
            listenable: _input,
            builder: (_, _) => _input.text.isEmpty
                ? Padding(padding: const EdgeInsets.only(right: 8), child: Keycap('↵'))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(tooltip: tr('Borrar', 'Clear'), onPressed: _input.clear, icon: const Icon(Icons.close)),
                      IconButton(tooltip: tr('Añadir', 'Add'), onPressed: () => _quickAdd(g), icon: const Icon(Icons.arrow_upward)),
                    ],
                  ),
          ),
        ],
      ),
    );
    if (chips.isEmpty) return bar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar,
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (icon, label, clear) in chips)
                InputChip(
                  avatar: Icon(icon, size: 16, color: brand),
                  label: Text(label),
                  onDeleted: clear,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
      ],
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
      onPlace: t.place == null ? null : () => _openPlace(t),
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
                  padding: const EdgeInsets.all(8),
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

  Widget _sectionLabel(String text, {Color? color, bool first = false}) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : 20, bottom: 8, left: 4),
    child: Text(
      text,
      style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: color ?? context.palette.secondary),
    ),
  );

  Widget _agenda(bool wide) {
    final p = context.palette;
    final items = store.agenda();
    if (items.isEmpty) {
      return Center(
        child: _Quiet(
          icon: Icons.event_available_outlined,
          title: tr('Sin tareas con día', 'No tasks with a day'),
          body: tr('Edita una tarea y pulsa «Asignar a un día»', 'Edit a task and tap "Assign to a day"'),
        ),
      );
    }
    final today = dateOnly(DateTime.now());
    final overdue = tr('Atrasadas', 'Overdue');
    String header(DateTime d) => dateOnly(d).isBefore(today) ? overdue : dayLabel(d);
    final children = <Widget>[];
    String? last;
    for (final (g, t) in items) {
      final h = header(t.day!);
      if (h != last) {
        children.add(_sectionLabel(h, color: h == overdue ? p.negative : null, first: last == null));
        last = h;
      }
      children.add(_taskItem(g, t, wide, showGroup: true));
    }
    return ListView(
      padding: _pad(wide).copyWith(top: wide ? 24 : 12, bottom: 48),
      children: children,
    );
  }

  Widget _results(String query, bool wide) {
    final items = store.search(query);
    if (items.isEmpty) {
      return Center(
        child: _Quiet(
          icon: Icons.search_off,
          title: tr('Sin resultados', 'No results'),
          body: tr('Prueba con otra palabra o parte de un enlace', 'Try another word or part of a link'),
        ),
      );
    }
    return ListView(
      padding: _pad(wide).copyWith(top: wide ? 24 : 12, bottom: 48),
      children: [for (final (g, t) in items) _taskItem(g, t, wide, showGroup: true)],
    );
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 24, color: p.muted),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(fontSize: 13, color: p.secondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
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
        child: Row(
          children: [
            const SizedBox(width: 4),
            AnimatedRotation(
              turns: expanded ? 0 : -.25,
              duration: quick,
              curve: ease,
              child: Icon(Icons.expand_more, color: p.muted),
            ),
            const SizedBox(width: 8),
            Text(
              tr('Completadas', 'Completed'),
              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: p.secondary),
            ),
            const SizedBox(width: 8),
            Text(
              '$count',
              style: TextStyle(fontFamily: mono, fontSize: 12, color: p.muted),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Divider()),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Quiet(
          icon: Icons.folder_outlined,
          title: tr('Sin grupos', 'No groups'),
          body: tr('Un grupo reúne tareas de un mismo tema, como «Cumpleaños»', 'A group gathers tasks on one topic, like "Birthday"'),
        ),
        FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.add, size: 18), label: Text(tr('Nuevo grupo', 'New group'))),
      ],
    ),
  );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.store,
    required this.view,
    required this.version,
    required this.dense,
    required this.search,
    required this.searchFocus,
    required this.onCollapse,
    required this.onSelect,
    required this.onAddGroup,
  });
  final AppStore store;
  final String view;
  final String version;

  /// Desktop rows are 36 tall; touch (drawer) rows 44.
  final bool dense;
  final TextEditingController search;
  final FocusNode searchFocus;
  final VoidCallback? onCollapse;
  final ValueChanged<String> onSelect;
  final VoidCallback onAddGroup;

  Widget _label(BuildContext context, String text, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
    child: SizedBox(
      height: 20,
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12, letterSpacing: 0.2, color: context.palette.muted)),
          ),
          ?trailing,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final due = store.dueTodayCount;
    return ColoredBox(
      color: p.sidebar,
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.only(left: 20, right: 12),
                child: Row(
                  children: [
                    const AppLogo(size: 20),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Quicktasktic',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (onCollapse != null)
                      IconButton(
                        tooltip: tr('Ocultar barra lateral', 'Hide sidebar'),
                        onPressed: onCollapse,
                        icon: const Icon(Icons.view_sidebar_outlined, size: 16),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                height: dense ? 36 : 44,
                child: TextField(
                  controller: search,
                  focusNode: searchFocus,
                  style: const TextStyle(fontSize: 13),
                  // Fill the fixed-height box instead of shrinking to the text.
                  expands: true,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.center,
                  decoration: InputDecoration(
                    hintText: tr('Buscar', 'Search'),
                    contentPadding: EdgeInsets.zero,
                    prefixIcon: Icon(Icons.search, size: 16, color: p.muted),
                    prefixIconConstraints: const BoxConstraints(minWidth: 36),
                    suffixIconConstraints: const BoxConstraints(minWidth: 36),
                    suffixIcon: search.text.isNotEmpty
                        ? IconButton(tooltip: tr('Limpiar búsqueda', 'Clear search'), onPressed: search.clear, icon: const Icon(Icons.close, size: 16))
                        : dense
                        ? const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [Keycap('Ctrl'), SizedBox(width: 4), Keycap('K')]),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            Expanded(
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label(context, tr('Navegación', 'Navigation')),
                    _NavTile(
                      leading: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: tr('Agenda', 'Agenda'),
                      count: due > 0 ? due : null,
                      countIsDue: true,
                      dense: dense,
                      selected: view == agendaView,
                      onTap: () => onSelect(agendaView),
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    _label(
                      context,
                      tr('Grupos', 'Groups'),
                      trailing: SizedBox.square(
                        dimension: 24,
                        child: IconButton(
                          tooltip: tr('Nuevo grupo', 'New group'),
                          onPressed: onAddGroup,
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.add, size: 16),
                        ),
                      ),
                    ),
                  ],
                ),
                itemCount: store.groups.length,
                onReorderItem: store.reorderGroups,
                proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
                itemBuilder: (_, i) {
                  final g = store.groups[i];
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey(g.id),
                    index: i,
                    child: _NavTile(
                      leading: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: groupColor(g.color), shape: BoxShape.circle),
                      ),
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
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'v$version · ${Abi.current().toString().replaceFirst('_', ' ')}',
                      style: TextStyle(fontFamily: mono, color: p.muted, fontSize: 11),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Acerca de', 'About'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(version: version))),
                    icon: const Icon(Icons.info_outline, size: 16),
                  ),
                  IconButton(
                    tooltip: tr('Configuración', 'Settings'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SettingsPage(store: store, version: version),
                      ),
                    ),
                    icon: const Icon(Icons.settings_outlined, size: 16),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.leading,
    required this.label,
    required this.selected,
    required this.dense,
    required this.onTap,
    this.count,
    this.countIsDue = false,
  });
  final Widget leading;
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
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: selected ? p.activeDecoration() : null,
          child: InkWell(
            onTap: onTap,
            hoverColor: p.hairline,
            child: SizedBox(
              height: dense ? 36 : 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(color: selected ? p.text : p.secondary),
                      child: SizedBox(width: 16, child: Center(child: leading)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: selected ? p.text : p.secondary),
                      ),
                    ),
                    if (count != null)
                      Text(
                        '$count',
                        style: TextStyle(fontFamily: mono, fontSize: 12, color: countIsDue ? brand : p.muted),
                      ),
                  ],
                ),
              ),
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
    child: Icon(Icons.check_rounded, color: Colors.white, size: size * .7),
  );
}
