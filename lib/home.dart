import 'dart:async';
import 'dart:ffi' show Abi;
import 'dart:math';
import 'dart:ui' show AppExitResponse;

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

  /// The task being dragged between sections; empty sections show up as targets meanwhile.
  Task? _drag;
  final _scroll = ScrollController();
  EdgeDraggingAutoScroller? _autoScroller;
  Offset _dragAt = Offset.zero;

  /// The filter chips are showing; closing them clears the choices, so nothing stays hidden unseen.
  bool _filtering = false;
  final _filters = <TaskFilter>{};

  bool _shown(Task t) => matchesFilters(t, _filters);

  void _warnHidden(Iterable<Task> added) {
    if (!added.every(_shown)) _snack(tr('Añadida, pero los filtros la ocultan', 'Added, but hidden by the filters'));
  }

  /// Wakes snoozed tasks and empties expired trash while the app is open.
  late final Timer _clock;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
    _lifecycle = AppLifecycleListener(onResume: _refresh, onExitRequested: _exit);
    store.problem.addListener(_warnProblem);
    if (store.problem.value != null) WidgetsBinding.instance.addPostFrameCallback((_) => _warnProblem());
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

  void _warnProblem() {
    final problem = store.problem.value;
    if (problem == null || !mounted) return;
    final path = store.file.path;
    _snack(switch (problem) {
      StoreProblem.unreadable => tr(
        'No se pudieron leer tus datos y la lista empieza vacía. El archivo anterior se conserva en ${store.file.parent.path}',
        'Your data could not be read, so the list starts empty. The previous file is kept in ${store.file.parent.path}',
      ),
      StoreProblem.unsaved => tr(
        'No se pudieron guardar los cambios. Comprueba el espacio libre y los permisos de $path',
        'Your changes could not be saved. Check the free space and the permissions of $path',
      ),
    }, sticky: true);
    if (problem == StoreProblem.unreadable) store.problem.value = null; // said once
  }

  /// Rebuilds even when nothing is due: "Tomorrow" and the trash countdown age on their own.
  void _refresh() {
    store.tick();
    setState(() {});
  }

  /// Closing the window right after a change must not cut its save short.
  Future<AppExitResponse> _exit() async {
    if (store.problem.value == StoreProblem.unsaved) store.changed(); // one more try
    await store.flush().catchError((_) {});
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    store.problem.removeListener(_warnProblem);
    _clock.cancel();
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get view {
    final v = store.lastView;
    if (v == agendaView || store.groupById(v) != null) return v!;
    return store.groups.isEmpty ? agendaView : store.tree().first.$1.id;
  }

  void _select(String id) {
    // The list is shared by every group: another one starts at its top.
    if (id != view && _scroll.hasClients) _scroll.jumpTo(0);
    store.lastView = id;
    store.changed();
    if (_scaffold.currentState?.isDrawerOpen ?? false) Navigator.pop(context);
  }

  /// [sticky] stays until closed by hand.
  void _snack(String text, {VoidCallback? undo, bool sticky = false}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          // Keep it inside the content area on desktop so it never covers the sidebar.
          width: MediaQuery.sizeOf(context).width >= 760 ? 460 : null,
          // Without this a notice with an action never leaves on its own.
          persist: sticky,
          showCloseIcon: sticky,
          duration: Duration(seconds: undo == null ? 4 : 8),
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

  Future<void> _newSubgroup(Group parent) async {
    final r = await editGroup(context, parent: parent);
    if (r == null) return;
    _select(store.addGroup(r.$1, r.$2, parent: parent.id).id);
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
    final all = store.subtree(g);
    final n = all.fold(0, (sum, x) => sum + x.tasks.length + x.snoozed.length + x.done.length);
    final subs = all.length - 1;
    if (!await confirm(
      context,
      tr('Eliminar «${g.name}»', 'Delete "${g.name}"'),
      subs == 0
          ? tr('Se eliminarán también sus tareas ($n). No se puede deshacer.', 'Its tasks ($n) will be deleted too. This cannot be undone.')
          : tr(
              'Se eliminarán también sus subgrupos ($subs) y tareas ($n). No se puede deshacer.',
              'Its subgroups ($subs) and tasks ($n) will be deleted too. This cannot be undone.',
            ),
    )) {
      return;
    }
    if (g.parent != null) store.lastView = g.parent;
    store.removeGroup(g);
  }

  // ---- task actions ----

  void _quickAdd(Group g) {
    final tasks = Task.fromLines(_input.text);
    if (tasks.isEmpty) return;
    store.addTasks(g, tasks);
    if (tasks.length > 1) _snack(tr('${tasks.length} tareas añadidas', '${tasks.length} tasks added'));
    _warnHidden(tasks);
    _input.clear();
    _inputFocus.requestFocus();
  }

  Future<void> _addWithSettings(Group g) async {
    // The first line is the title; any further lines become the note.
    final lines = _input.text.trim().split(RegExp(r'\r?\n'));
    final t = lines.first.isEmpty ? Task.create(title: '') : Task.fromInput(lines.first);
    if (lines.length > 1) t.note = lines.skip(1).join('\n').trim();
    if (await editTask(context, t, defaultWake: store.defaultWake, isNew: true)) {
      store.addTask(g, t);
      store.tick();
      _warnHidden([t]);
      _input.clear();
    }
  }

  /// The check button and right swipe: complete, un-archive or restore from the trash.
  void _toggle(Group g, Task t) {
    switch (g.sectionOf(t)) {
      case null:
        return;
      case Section.trash:
        store.move(g, t, t.done ? Section.done : (t.snoozed ? Section.snoozed : Section.pending));
        store.tick();
        _snack(tr('Tarea restaurada', 'Task restored'));
      case Section.done:
        store.move(g, t, Section.pending);
        _snack(tr('Tarea desarchivada', 'Task unarchived'));
      case Section.pending || Section.snoozed:
        final undo = store.move(g, t, Section.done);
        _snack(tr('Completada: ${t.title}', 'Completed: ${t.title}'), undo: undo);
    }
  }

  Future<bool> _confirmDelete(Group g, Task t) async =>
      // Deleting for good always asks; moving to the trash only if the setting says so.
      (!store.confirmDelete && g.sectionOf(t) != Section.trash) ||
      await confirm(
        context,
        tr('Eliminar tarea', 'Delete task'),
        g.sectionOf(t) == Section.trash
            ? tr('«${t.title}» se eliminará para siempre.', '"${t.title}" will be deleted for good.')
            : tr('«${t.title}» irá a la papelera.', '"${t.title}" will move to the trash.'),
      );

  /// To the trash; from the trash, for good.
  void _delete(Group g, Task t) {
    if (g.sectionOf(t) == Section.trash) {
      _snack(tr('Eliminada para siempre', 'Deleted for good'), undo: store.removeTask(g, t));
    } else {
      _snack(tr('Movida a la papelera', 'Moved to trash'), undo: store.move(g, t, Section.trash));
    }
  }

  Future<void> _trash(Group g, Task t) async {
    if (await _confirmDelete(g, t) && mounted) _delete(g, t);
  }

  /// A drop on a section header, or on the card at [at].
  Future<void> _drop(Group g, Task t, Section to, {int? at}) async {
    final from = g.sectionOf(t);
    if (to == Section.trash && from != to && !(await _confirmDelete(g, t) && mounted)) return;
    final undo = store.move(g, t, to, at: at);
    store.tick();
    if (from == to) return;
    _snack(switch (to) {
      Section.pending => tr('Movida a pendientes', 'Moved to pending'),
      Section.snoozed => tr('Tarea pospuesta', 'Task snoozed'),
      Section.done => tr('Completada: ${t.title}', 'Completed: ${t.title}'),
      Section.trash => tr('Movida a la papelera', 'Moved to trash'),
    }, undo: undo);
  }

  Future<void> _edit(Group g, Task t) async {
    if (!await editTask(context, t, defaultWake: store.defaultWake)) return;
    final at = g.sectionOf(t);
    if (t.snoozed && at == Section.pending) {
      store.move(g, t, Section.snoozed);
    } else if (!t.snoozed && at == Section.snoozed) {
      store.move(g, t, Section.pending, at: 0);
    } else {
      store.changed();
    }
    store.tick();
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
      await Clipboard.setData(ClipboardData(text: t.url == null ? t.title : shownUrl(t.url!)));
      if (mounted) _snack(tr('Copiado', 'Copied'));
      return;
    }
    final uri = Uri.tryParse(t.url!);
    // An imported task can point anywhere, and opening a file may run it.
    if (uri != null &&
        !const ['http', 'https', 'mailto', 'tel'].contains(uri.scheme) &&
        !await confirm(
          context,
          tr('Abrir enlace', 'Open link'),
          tr(
            '«${t.url}» no es una web, un email ni un teléfono: puede abrir un archivo o un programa. Ábrelo solo si te fías.',
            '"${t.url}" is not a web page, email or phone: it may open a file or a program. Open it only if you trust it.',
          ),
          action: tr('Abrir', 'Open'),
        )) {
      return;
    }
    final ok = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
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
            ? (
                Icons.folder_outlined,
                tr('Grupos', 'Groups'),
                group.name,
                _filters.isEmpty ? '${group.tasks.length}' : '${group.tasks.where(_shown).length}/${group.tasks.length}',
              )
            : (Icons.calendar_today_outlined, tr('Agenda', 'Agenda'), tr('Agenda', 'Agenda'), monthYear(DateTime.now()));
        final menu = group == null ? null : _groupMenu(group);
        // Gone at the deepest level.
        final subgroup = group == null || store.path(group).length > maxDepth
            ? null
            : IconButton(
                tooltip: tr('Nuevo subgrupo', 'New subgroup'),
                onPressed: () => _newSubgroup(group),
                icon: const Icon(Icons.create_new_folder_outlined),
              );
        final filter = store.groups.isEmpty
            ? null
            : IconButton(
                tooltip: tr('Filtrar', 'Filter'),
                onPressed: () => setState(() {
                  _filtering = !_filtering;
                  _filters.clear();
                }),
                icon: Icon(Icons.filter_list, color: _filtering ? brand : null),
              );
        // The search field may be out of sight (drawer or hidden sidebar): this is the way out.
        final clear = query.isEmpty || (wide && _sidebarOpen)
            ? null
            : IconButton(tooltip: tr('Limpiar búsqueda', 'Clear search'), onPressed: _search.clear, icon: const Icon(Icons.close));
        final body = query.isNotEmpty
            ? _results(query, wide)
            : store.groups.isEmpty
            ? _EmptyState(onCreate: _newGroup)
            : group == null
            ? _agenda(wide)
            : _groupView(group, wide);
        // Always a Column, so opening the chips keeps the list's scroll position.
        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            !wide && group?.parent != null ? Padding(padding: _pad(wide).copyWith(top: 8), child: _crumbs(group!)) : const SizedBox.shrink(),
            _filtering && filter != null ? _filterBar(wide) : const SizedBox.shrink(),
            Expanded(child: body),
          ],
        );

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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 56,
                          child: Padding(
                            padding: EdgeInsets.only(left: _sidebarOpen ? 32 : 12, right: _pad(wide).right - 12),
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
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: group != null ? _crumbs(group) : Text(crumb, style: TextStyle(fontSize: 13, color: p.secondary)),
                                  ),
                                ),
                                ?clear,
                                ?subgroup,
                                ?filter,
                                ?menu,
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: _pad(wide).copyWith(top: 4),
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
                        const SizedBox(height: 16),
                        const Divider(),
                        Expanded(child: content),
                      ],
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
              actions: [?clear, ?subgroup, ?filter, ?menu, const SizedBox(width: 4)],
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
          // A scope, so that focus falls back here, below the shortcuts, when a field loses it.
          child: FocusScope(autofocus: true, child: page),
        );
      },
    );
  }

  /// "Groups / Parent / Group"; the groups above are links.
  Widget _crumbs(Group g) {
    final p = context.palette;
    final style = TextStyle(fontSize: 13, color: p.secondary);
    // Long names are cut with "…" instead of running off the line.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 2),
          child: Text(tr('Grupos', 'Groups'), style: style),
        ),
        for (final x in store.path(g)) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text('/', style: TextStyle(fontSize: 13, color: p.muted)),
          ),
          Flexible(
            child: InkWell(
              onTap: x == g ? null : () => _select(x.id),
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Text(
                  x.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: x == g ? style.copyWith(color: p.text) : style,
                ),
              ),
            ),
          ),
        ],
      ],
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

  /// Limits the content to a readable width with padding, so the list and its scrollbar still reach the window's edge.
  EdgeInsets _pad(bool wide) {
    if (!wide) return const EdgeInsets.symmetric(horizontal: 16);
    final pane = MediaQuery.sizeOf(context).width - (_sidebarOpen ? 256 : 0);
    return EdgeInsets.only(left: 32, right: max(32, pane - 1048));
  }

  Widget _filterBar(bool wide) => Padding(
    padding: _pad(wide).copyWith(top: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (f, label) in [
          (TaskFilter.high, tr('Alta', 'High')),
          (TaskFilter.mid, tr('Media', 'Mid')),
          (TaskFilter.low, tr('Baja', 'Low')),
          (TaskFilter.optional, tr('Opcionales', 'Optional')),
          (TaskFilter.required, tr('No opcionales', 'Not optional')),
          (TaskFilter.day, tr('Con día', 'With a day')),
          (TaskFilter.link, tr('Con enlace', 'With a link')),
          (TaskFilter.note, tr('Con nota', 'With a note')),
        ])
          FilterChip(
            label: Text(label),
            selected: _filters.contains(f),
            onSelected: (on) => setState(() => on ? _filters.add(f) : _filters.remove(f)),
            visualDensity: VisualDensity.compact,
          ),
      ],
    ),
  );

  Widget _noMatch() => _Quiet(
    icon: Icons.filter_list_off,
    title: tr('Nada con estos filtros', 'Nothing matches these filters'),
    body: tr('Quita alguno para ver más tareas', 'Remove one to see more tasks'),
  );

  Widget _groupView(Group g, bool wide) {
    final dragFrom = _drag == null ? null : g.sectionOf(_drag!);
    // Every sliver is always present: adding one mid-drag would rebuild the card being dragged.
    List<Widget> section(Section s, String label, bool open, void Function(bool) setOpen) {
      final items = g.list(s).where(_shown).toList();
      return [
        SliverPadding(
          padding: _pad(wide),
          sliver: SliverToBoxAdapter(
            child: items.isEmpty && _drag == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: DragTarget<Task>(
                      onWillAcceptWithDetails: (d) => g.sectionOf(d.data) != s,
                      onAcceptWithDetails: (d) => _drop(g, d.data, s),
                      builder: (_, over, _) => _SectionHeader(
                        label: label,
                        count: items.length,
                        expanded: open,
                        highlight: over.isNotEmpty,
                        onTap: () {
                          setOpen(!open);
                          store.changed();
                        },
                      ),
                    ),
                  ),
          ),
        ),
        SliverPadding(
          padding: _pad(wide).copyWith(top: open && items.isNotEmpty ? 8 : 0),
          sliver: _taskList(g, open ? items : const [], wide),
        ),
      ];
    }

    final pending = g.tasks.where(_shown).toList();
    return Listener(
      // The list scrolls when a drag nears its top or bottom edge.
      onPointerMove: (e) {
        if (_drag == null) return;
        _dragAt = e.position;
        _edgeScroll();
      },
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: _pad(wide).copyWith(top: wide ? 16 : 12, bottom: 16),
            sliver: SliverToBoxAdapter(child: _addBar(g, wide)),
          ),
          SliverPadding(padding: _pad(wide), sliver: _taskList(g, pending, wide)),
          SliverPadding(
            padding: _pad(wide),
            sliver: SliverToBoxAdapter(
              child: dragFrom != null && dragFrom != Section.pending
                  ? DragTarget<Task>(
                      onAcceptWithDetails: (d) => _drop(g, d.data, Section.pending),
                      builder: (_, over, _) => _PendingDrop(highlight: over.isNotEmpty),
                    )
                  : g.tasks.isEmpty
                  ? _Quiet(
                      icon: Icons.task_alt,
                      title: tr('Nada pendiente', 'Nothing pending'),
                      body: tr('Escribe arriba para añadir una tarea', 'Type above to add a task'),
                    )
                  : pending.isEmpty
                  ? _noMatch()
                  : null,
            ),
          ),
          ...section(Section.snoozed, tr('Pospuestas', 'Snoozed'), store.showSnoozed, (v) => store.showSnoozed = v),
          ...section(Section.done, tr('Completadas', 'Completed'), store.showCompleted, (v) => store.showCompleted = v),
          ...section(Section.trash, tr('Papelera', 'Trash'), store.showTrash, (v) => store.showTrash = v),
          const SliverToBoxAdapter(child: SizedBox(height: 48)),
        ],
      ),
    );
  }

  /// Cards are found by key, so one that shifts keeps its unfolded note and its open menu.
  Widget _taskList(Group g, List<Task> items, bool wide) => SliverList.builder(
    itemCount: items.length,
    itemBuilder: (_, i) => _taskItem(g, items[i], wide, draggable: true),
    findChildIndexCallback: (key) {
      final i = items.indexWhere((t) => ValueKey(t.id) == key);
      return i < 0 ? null : i;
    },
  );

  void _edgeScroll() {
    if (_drag == null || !_scroll.hasClients) return;
    // Called again after every step, so it keeps going while the pointer rests at the edge.
    _autoScroller ??= EdgeDraggingAutoScroller(_scroll.position.context as ScrollableState, onScrollViewScrolled: _edgeScroll, velocityScalar: 20);
    _autoScroller!.startAutoScrollIfNecessary(Rect.fromCircle(center: _dragAt, radius: 32));
  }

  void _endDrag() {
    _autoScroller?.stopAutoScroll();
    _autoScroller = null;
    if (mounted) setState(() => _drag = null);
  }

  Widget _addBar(Group g, bool wide) {
    final p = context.palette;
    return Container(
      key: const ValueKey('add-bar'),
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: p.cardDecoration(radius: 10),
      child: Row(
        children: [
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
                textAlignVertical: TextAlignVertical.center,
                style: const TextStyle(fontSize: 14, height: 1.4),
                decoration: InputDecoration(
                  hintText: tr('Añadir tarea o pegar un enlace', 'Add a task or paste a link'),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
          ),
          IconButton(tooltip: tr('Ajustes de la nueva tarea', 'New task settings'), onPressed: () => _addWithSettings(g), icon: const Icon(Icons.tune)),
          ListenableBuilder(
            listenable: _input,
            builder: (_, _) => _input.text.isEmpty
                // On a phone Enter starts a new line, so the hint would lie.
                ? (wide
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Icon(Icons.keyboard_return, size: 16, color: p.muted),
                        )
                      : const SizedBox.shrink())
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
  }

  /// Trash cards: how long until they are deleted for good.
  (IconData, String)? _status(Task t, Section s) {
    if (s == Section.snoozed) {
      final w = t.wakeAt;
      return (Icons.snooze, w == null ? tr('Pospuesta', 'Snoozed') : '${dayLabel(w)} ${TimeOfDay.fromDateTime(w).format(context)}');
    }
    if (s != Section.trash || store.trashDays == 0 || t.deletedAt == null) return null;
    final left = t.deletedAt!.add(Duration(days: store.trashDays)).difference(DateTime.now());
    final days = (left.inMinutes / Duration.minutesPerDay).ceil();
    return (Icons.auto_delete_outlined, days <= 1 ? tr('Se borra en 1 día', 'Deletes in 1 day') : tr('Se borra en $days días', 'Deletes in $days days'));
  }

  Widget _taskItem(Group g, Task t, bool wide, {bool draggable = false, bool showGroup = false}) {
    final p = context.palette;
    final s = g.sectionOf(t)!;
    final trashed = s == Section.trash;
    TaskCard card([Widget? handle]) => TaskCard(
      task: t,
      trashed: trashed,
      status: _status(t, s),
      groupLabel: showGroup ? store.path(g).map((x) => x.name).join(' / ') : null,
      onToggle: () => _toggle(g, t),
      onTap: () => _tap(t),
      onEdit: s == Section.pending || s == Section.snoozed ? () => _edit(g, t) : null,
      onPlace: t.place == null ? null : () => _openPlace(t),
      onSnooze: s == Section.pending ? () => _drop(g, t, Section.snoozed) : null,
      onTrash: s == Section.pending || s == Section.snoozed ? () => _trash(g, t) : null,
      // Phones delete by swiping; in the trash the button is the obvious way out.
      onDelete: wide || trashed
          ? () async {
              if (await _confirmDelete(g, t)) _delete(g, t);
            }
          : null,
      dragHandle: handle,
    );
    Widget swipe(Widget child) => Dismissible(
      key: ValueKey('swipe-${s.name}-${t.id}'),
      background: _SwipeBg(
        icon: switch (s) {
          Section.done => Icons.unarchive_outlined,
          Section.trash => Icons.restore_from_trash_outlined,
          _ => Icons.check,
        },
        color: brand,
        left: true,
      ),
      secondaryBackground: _SwipeBg(icon: trashed ? Icons.delete_forever_outlined : Icons.delete_outline, color: p.negative, left: false),
      confirmDismiss: (dir) async => dir == DismissDirection.startToEnd || await _confirmDelete(g, t),
      onDismissed: (dir) => dir == DismissDirection.startToEnd ? _toggle(g, t) : _delete(g, t),
      child: child,
    );

    if (!draggable) {
      return Padding(key: ValueKey(t.id), padding: const EdgeInsets.only(bottom: 6), child: swipe(card()));
    }
    return Padding(
      key: ValueKey(t.id),
      padding: const EdgeInsets.only(bottom: 6),
      child: LayoutBuilder(
        builder: (itemContext, box) {
          // Solid, so completed and trashed cards stay readable; slightly see-through to show the target.
          final feedback = Opacity(
            opacity: .85,
            child: SizedBox(
              width: box.maxWidth,
              child: Material(color: p.card, elevation: 8, shadowColor: Colors.black45, borderRadius: BorderRadius.circular(12), child: card()),
            ),
          );
          // Keep the card under the pointer where it was grabbed, not where the handle starts.
          Offset anchor(Draggable<Object> _, BuildContext _, Offset position) => (itemContext.findRenderObject()! as RenderBox).globalToLocal(position);
          void start() => setState(() => _drag = t);
          final handle = !wide
              ? null
              : Draggable<Task>(
                  data: t,
                  feedback: feedback,
                  dragAnchorStrategy: anchor,
                  onDragStarted: start,
                  onDragCompleted: _endDrag,
                  onDraggableCanceled: (_, _) => _endDrag(),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.drag_indicator, size: 20, color: p.muted),
                    ),
                  ),
                );
          Widget child = swipe(card(handle));
          if (!wide) {
            child = LongPressDraggable<Task>(
              data: t,
              feedback: feedback,
              dragAnchorStrategy: anchor,
              onDragStarted: start,
              onDragCompleted: _endDrag,
              onDraggableCanceled: (_, _) => _endDrag(),
              child: child,
            );
          }
          return DragTarget<Task>(
            onWillAcceptWithDetails: (d) => d.data != t,
            // Takes this card's place: below it when coming from above, above it otherwise.
            onAcceptWithDetails: (d) => _drop(g, d.data, s, at: g.list(s).indexOf(t)),
            builder: (_, over, _) {
              final from = over.isEmpty ? -1 : g.list(s).indexOf(over.first!);
              final line = BorderSide(color: over.isEmpty ? Colors.transparent : brand, width: 2);
              final below = from >= 0 && from < g.list(s).indexOf(t);
              return DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border(top: below ? BorderSide.none : line, bottom: below ? line : BorderSide.none),
                ),
                child: Opacity(opacity: _drag == t ? .35 : 1, child: child),
              );
            },
          );
        },
      ),
    );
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
    for (final (g, t) in items.where((e) => _shown(e.$2))) {
      final h = header(t.day!);
      if (h != last) {
        children.add(_sectionLabel(h, color: h == overdue ? p.negative : null, first: last == null));
        last = h;
      }
      children.add(_taskItem(g, t, wide, showGroup: true));
    }
    return ListView(
      padding: _pad(wide).copyWith(top: wide ? 16 : 12, bottom: 48),
      children: children.isEmpty ? [_noMatch()] : children,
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
    final cards = [
      for (final (g, t) in items)
        if (_shown(t)) _taskItem(g, t, wide, showGroup: true),
    ];
    return ListView(
      padding: _pad(wide).copyWith(top: wide ? 16 : 12, bottom: 48),
      children: cards.isEmpty ? [_noMatch()] : cards,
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

/// Collapsible section title; also a place to drop a dragged task.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.count, required this.expanded, required this.highlight, required this.onTap});
  final String label;
  final int count;
  final bool expanded;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: highlight ? brand.withValues(alpha: .18) : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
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
                label,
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
      ),
    );
  }
}

/// Shown while dragging a snoozed, completed or deleted task: drop here to make it pending.
class _PendingDrop extends StatelessWidget {
  const _PendingDrop({required this.highlight});
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: highlight ? brand.withValues(alpha: .18) : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: highlight ? brand : p.muted),
      ),
      child: Text(tr('Suelta aquí para dejarla pendiente', 'Drop here to make it pending'), style: TextStyle(fontSize: 13, color: p.secondary)),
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
    final tree = store.tree();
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
                  // Several lines only in name (see below): Enter searches instead of breaking the line.
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.search,
                  // The drawer covers the results.
                  onSubmitted: dense ? null : (_) => Navigator.pop(context),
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
                    const SizedBox(height: 16),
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
                itemCount: tree.length,
                onReorderItem: store.reorderGroups,
                proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
                itemBuilder: (_, i) {
                  final (g, depth) = tree[i];
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey(g.id),
                    index: i,
                    child: _NavTile(
                      depth: depth,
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
    this.depth = 0,
  });
  final Widget leading;
  final String label;
  final bool selected;
  final bool dense;
  final VoidCallback onTap;
  final int? count;

  /// Subgroup nesting; indents the row.
  final int depth;

  /// Due-today count: the one number in the sidebar that gets the accent.
  final bool countIsDue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(12 + 16.0 * depth, 1, 12, 1),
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

/// The app mark: the very image the builds use as launcher icon.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset('linux/packaging/quicktasktic.png', width: size, height: size, filterQuality: FilterQuality.medium);
}
