import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show mergeSort;
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'models.dart';

/// Special view id for the agenda (tasks by day), next to the group ids.
const agendaView = '_agenda';

/// Levels of subgroups below a top-level group.
const maxDepth = 2;

/// Something about the data file the user has to know.
enum StoreProblem { unreadable, unsaved }

/// All app state. Saved to one JSON file on this device; nothing leaves it.
class AppStore extends ChangeNotifier {
  AppStore(this.file);

  final File file;
  final List<Group> groups = [];

  ThemeMode themeMode = ThemeMode.dark;

  /// 'system', or a code from `languages` (l10n.dart).
  String language = 'system';
  bool openLinksOnTap = true;
  bool confirmDelete = false;
  bool showCompleted = false;
  bool showSnoozed = false;
  bool showTrash = false;

  /// How long a snooze lasts unless a time is picked; 0 means until tomorrow at 9:00.
  int snoozeHours = 0;

  /// Days a task stays in the trash; 0 keeps it until deleted by hand.
  int trashDays = 30;

  /// False only on a fresh install until the first-run setup page is finished;
  /// files from before the setup page existed count as done.
  bool setupDone = true;
  String? lastView;

  final problem = ValueNotifier<StoreProblem?>(null);

  Future<void> _pending = Future.value();

  /// [file] is unreadable and still in its place: nothing may be written over it.
  bool _damaged = false;

  /// The next save also deletes the unreadable copies kept aside.
  bool _dropCopies = false;

  Future<void> load() async {
    if (!await file.exists()) {
      _seed();
      changed();
      return flush().catchError((_) {}); // told through [problem]; the app has to open anyway
    }
    try {
      _apply(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      _damaged = true;
      groups.clear();
      problem.value = StoreProblem.unreadable;
      return _setAside().catchError((_) {}); // read-only or in use: every save tries again first
    }
    tick();
  }

  /// Keeps the unreadable file instead of overwriting the user's data.
  Future<void> _setAside() async {
    if (!_damaged) return;
    // Gone when the user moved it by hand meanwhile.
    if (await file.exists()) await file.rename('${file.path}.corrupt-${DateTime.now().millisecondsSinceEpoch}');
    _damaged = false;
  }

  void _apply(Map<String, dynamic> j) {
    final s = (j['settings'] as Map<String, dynamic>?) ?? {};
    final parsed = [for (final g in (j['groups'] as List? ?? [])) Group.fromJson(g as Map<String, dynamic>)];
    groups
      ..clear()
      ..addAll(parsed);
    _tidyParents();
    themeMode = ThemeMode.values.asNameMap()[s['themeMode']] ?? ThemeMode.dark;
    language = s['language'] as String? ?? 'system';
    openLinksOnTap = s['openLinksOnTap'] as bool? ?? true;
    confirmDelete = s['confirmDelete'] as bool? ?? false;
    showCompleted = s['showCompleted'] as bool? ?? false;
    showSnoozed = s['showSnoozed'] as bool? ?? false;
    showTrash = s['showTrash'] as bool? ?? false;
    trashDays = max(0, (s['trashDays'] as num?)?.toInt() ?? 30);
    snoozeHours = max(0, (s['snoozeHours'] as num?)?.toInt() ?? 0);
    setupDone = s['setupDone'] as bool? ?? true;
    lastView = s['lastView'] as String?;
  }

  /// A missing parent or a loop would hide a group, and too deep a one would push the sidebar off:
  /// the first go to the top level, the last move up to the deepest level allowed.
  void _tidyParents() {
    for (final g in groups) {
      final seen = {g.id};
      for (var id = g.parent; id != null; id = groupById(id)!.parent) {
        if (groupById(id) == null || !seen.add(id)) {
          g.parent = null;
          break;
        }
      }
    }
    // Parents come first in [tree], so theirs are already settled.
    for (final (g, _) in tree()) {
      while (path(g).length > maxDepth + 1) {
        g.parent = groupById(g.parent)!.parent;
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'app': 'quicktasktic',
    'version': 1,
    'settings': {
      'themeMode': themeMode.name,
      'language': language,
      'openLinksOnTap': openLinksOnTap,
      'confirmDelete': confirmDelete,
      'showCompleted': showCompleted,
      'showSnoozed': showSnoozed,
      'showTrash': showTrash,
      'trashDays': trashDays,
      'snoozeHours': snoozeHours,
      'setupDone': setupDone,
      'lastView': ?lastView,
    },
    'groups': groups.map((g) => g.toJson()).toList(),
  };

  /// Writes are chained so two saves never race; tmp + rename keeps the file whole.
  /// A failed write does not block later ones.
  Future<void> _save() => _pending = _pending.catchError((_) {}).then((_) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(const JsonEncoder.withIndent(' ').convert(toJson()), flush: true);
    await _setAside();
    await tmp.rename(file.path);
    if (_dropCopies) {
      await for (final f in file.parent.list()) {
        if (f.path.startsWith('${file.path}.corrupt-')) await f.delete();
      }
      _dropCopies = false;
    }
  });

  /// Call after mutating any group, task or setting.
  void changed() {
    notifyListeners();
    _save().then(
      (_) {
        if (problem.value == StoreProblem.unsaved) problem.value = null;
      },
      onError: (Object e) {
        debugPrint('Quicktasktic: save failed: $e');
        // Through null, so every failed save warns again.
        problem
          ..value = null
          ..value = StoreProblem.unsaved;
      },
    );
  }

  Future<void> flush() => _pending;

  /// Sample data on first run, in the device language.
  void _seed() {
    lang = resolveLang(language);
    setupDone = false;
    final welcome = Group(
      id: newId(),
      name: tr('Primeros pasos', 'Getting started'),
      color: 'blue',
      tasks: [
        Task.create(title: tr('Pega un enlace en la barra de arriba para crear una tarea', 'Paste a link in the bar above to create a task')),
        Task.create(title: tr('Vídeo para ver luego', 'Video to watch later'), url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        Task.create(title: tr('Repositorio del proyecto', 'Project repository'), url: 'https://github.com/ChoiceZero/quicktasktic'),
        Task.create(
          title: tr('Las notas largas se pliegan', 'Long notes fold away'),
          note: tr(
            'Escribe todo lo que quieras en la nota de una tarea. Si ocupa más de dos líneas, la tarjeta solo muestra el principio y puedes desplegarla con «Ver más».\nLos enlaces de YouTube, música, código, mapas, documentos, email y teléfono tienen su propio color.',
            'Write as much as you like in a task note. If it takes more than two lines, the card shows only the start and you can unfold it with "Show more".\nYouTube, music, code, maps, document, email and phone links each get their own colour.',
          ),
        ),
        Task.create(title: tr('Arrastra las tarjetas para ordenarlas', 'Drag cards to reorder them'), day: DateTime.now()),
      ],
    );
    final done = Task.create(title: tr('Marca una tarea como hecha: baja a Completadas', 'Mark a task as done: it moves to Completed'));
    done.doneAt = DateTime.now();
    welcome.done.add(done);
    groups.addAll([
      welcome,
      Group(
        id: newId(),
        name: tr('Cumpleaños', 'Birthday'),
        color: 'pink',
        tasks: [
          Task.create(title: tr('Comprar la tarta', 'Buy the cake'), day: DateTime.now().add(const Duration(days: 1))),
          Task.create(title: tr('Enviar invitaciones', 'Send invitations')),
          Task.create(title: tr('Playlist de la fiesta', 'Party playlist'), url: 'https://open.spotify.com/'),
          Task.create(title: tr('Cómo llegar al local', 'Directions to the venue'), url: 'https://www.openstreetmap.org/'),
        ],
      ),
    ]);
  }

  Group? groupById(String? id) {
    for (final g in groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  Group addGroup(String name, String color, {String? parent}) {
    final g = Group(id: newId(), name: name, color: color, parent: parent);
    groups.add(g);
    changed();
    return g;
  }

  /// Every group under [parent] (all of them when null), each followed by its subgroups, with its depth.
  List<(Group, int)> tree([String? parent, int depth = 0]) => [
    for (final g in groups)
      if (g.parent == parent) ...[(g, depth), ...tree(g.id, depth + 1)],
  ];

  /// [g] and everything inside it.
  List<Group> subtree(Group g) => [g, for (final (child, _) in tree(g.id)) child];

  /// From the top-level group down to [g].
  List<Group> path(Group g) {
    final parent = groupById(g.parent);
    return [if (parent != null) ...path(parent), g];
  }

  /// Removes [g] with its subgroups.
  void removeGroup(Group g) {
    final gone = subtree(g).toSet();
    groups.removeWhere(gone.contains);
    changed();
  }

  /// Indexes as shown by [tree]; [to] is the final one. A group stays under its parent.
  void reorderGroups(int from, int to) {
    final shown = [for (final (g, _) in tree()) g];
    final g = shown.removeAt(from);
    Group? next;
    for (final other in shown.skip(to)) {
      if (other.parent == g.parent) {
        next = other;
        break;
      }
    }
    groups.remove(g);
    groups.insert(next == null ? groups.length : groups.indexOf(next), g);
    changed();
  }

  /// On top of the pending list, or of the snoozed one when [t] is snoozed.
  void addTask(Group g, Task t) {
    g.list(t.snoozed ? Section.snoozed : Section.pending).insert(0, t);
    changed();
  }

  /// Adds [ts] on top, keeping their order (first line ends up first).
  void addTasks(Group g, List<Task> ts) {
    g.tasks.insertAll(0, ts);
    changed();
  }

  /// When a task snoozed without a chosen time comes back.
  DateTime defaultWake([DateTime? now]) {
    final d = now ?? DateTime.now();
    return snoozeHours > 0 ? d.add(Duration(hours: snoozeHours)) : DateTime(d.year, d.month, d.day + 1, 9);
  }

  /// Moves [t] to section [to], or reorders it there. [at] is the final index; by default
  /// the end of the pending list and the top of the others. Returns a callback that undoes it.
  VoidCallback move(Group g, Task t, Section to, {int? at}) {
    final from = g.sectionOf(t);
    if (from == null) return () {};
    final index = g.list(from).indexOf(t);
    final (doneAt, deletedAt, snoozed, wakeAt) = (t.doneAt, t.deletedAt, t.snoozed, t.wakeAt);
    g.list(from).removeAt(index);
    if (to == Section.trash) {
      t.deletedAt ??= DateTime.now();
    } else {
      t.deletedAt = null;
      t.doneAt = to == Section.done ? t.doneAt ?? DateTime.now() : null;
      if (to != Section.snoozed) {
        t.wakeAt = null;
      } else if (!t.snoozed || (from == Section.trash && (t.wakeAt?.isBefore(DateTime.now()) ?? false))) {
        t.wakeAt = defaultWake();
      }
      t.snoozed = to == Section.snoozed;
    }
    final list = g.list(to);
    list.insert((at ?? (to == Section.pending ? list.length : 0)).clamp(0, list.length), t);
    changed();
    return () {
      final now = g.sectionOf(t);
      if (now == null) return;
      g.list(now).remove(t);
      t
        ..doneAt = doneAt
        ..deletedAt = deletedAt
        ..snoozed = snoozed
        ..wakeAt = wakeAt;
      final back = g.list(from);
      back.insert(index.clamp(0, back.length), t);
      changed();
    };
  }

  /// Deletes [t] for good; returns a callback that puts it back where it was.
  VoidCallback removeTask(Group g, Task t) {
    final from = g.sectionOf(t);
    if (from == null) return () {};
    final list = g.list(from);
    final i = list.indexOf(t);
    list.removeAt(i);
    changed();
    return () {
      list.insert(i.clamp(0, list.length), t);
      changed();
    };
  }

  /// Brings back snoozed tasks whose time has come and empties expired trash.
  void tick({DateTime? now}) {
    final at = now ?? DateTime.now();
    var dirty = false;
    for (final g in groups) {
      final woken = [
        for (final t in g.snoozed)
          if (t.wakeAt != null && !t.wakeAt!.isAfter(at)) t,
      ];
      for (final t in woken) {
        g.snoozed.remove(t);
        t
          ..snoozed = false
          ..wakeAt = null;
      }
      g.tasks.insertAll(0, woken);
      final before = g.trash.length;
      if (trashDays > 0) {
        g.trash.removeWhere((t) => t.deletedAt != null && !t.deletedAt!.add(Duration(days: trashDays)).isAfter(at));
      }
      dirty = dirty || woken.isNotEmpty || g.trash.length != before;
    }
    if (dirty) changed();
  }

  /// Pending tasks that have a day, soonest first.
  List<(Group, Task)> agenda() {
    final items = [
      for (final g in groups)
        for (final t in g.tasks)
          if (t.day != null) (g, t),
    ];
    // List.sort shuffles tasks of the same day once there are more than 32.
    mergeSort(items, compare: (a, b) => a.$2.day!.compareTo(b.$2.day!));
    return items;
  }

  /// Tasks whose title, link or note contain [query] (any case), pending first. Trash excluded.
  List<(Group, Task)> search(String query) {
    final q = query.trim().toLowerCase();
    bool hit(Task t) => '${t.title}\n${t.url ?? ''}\n${t.place ?? ''}\n${t.note}'.toLowerCase().contains(q);
    return [
      for (final g in groups)
        for (final t in g.tasks)
          if (hit(t)) (g, t),
      for (final g in groups)
        for (final t in [...g.snoozed, ...g.done])
          if (hit(t)) (g, t),
    ];
  }

  int get dueTodayCount {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return agenda().where((e) => e.$2.day!.isBefore(tomorrow)).length;
  }

  /// Full backup, or just [only] with its subgroups (the file still imports like a backup).
  String exportJson({Group? only}) {
    final j = toJson();
    // A single group is for sharing: its deleted tasks stay here.
    if (only != null) {
      j['groups'] = [for (final g in subtree(only)) g.toJson()..remove('trash')];
      (j['groups'] as List<Map<String, dynamic>>).first.remove('parent');
    }
    return const JsonEncoder.withIndent(' ').convert(j);
  }

  /// Readable checklist of every group (or just [only]), for notes apps.
  String exportMarkdown({Group? only}) {
    final b = StringBuffer();
    final listed = only == null ? tree() : [(only, 0), ...tree(only.id, 1)];
    for (final (g, depth) in listed) {
      b.writeln('${'#' * (depth + 2)} ${g.name}\n');
      for (final t in [...g.tasks, ...g.snoozed, ...g.done]) {
        final title = t.url == null ? t.title : '[${t.title}](${t.url})';
        final day = t.day == null ? '' : ' · ${t.day!.toIso8601String().substring(0, 10)}';
        final place = t.place == null ? '' : ' · 📍 ${t.place}';
        final progress = t.progress > 0 ? ' · ${t.progress}%' : '';
        final priority = t.priority == null ? '' : ' · ${tr('prioridad', 'priority')} ${priorityLabel(t.priority!).toLowerCase()}';
        final optional = t.optional ? ' · ${tr('opcional', 'optional')}' : '';
        b.writeln('- [${t.done ? 'x' : ' '}] $title$day$place$progress$priority$optional');
        for (final line in t.note.split('\n').where((l) => l.trim().isNotEmpty)) {
          b.writeln('  > $line');
        }
      }
      b.writeln();
    }
    return b.toString();
  }

  /// Imports a backup. [replace] swaps everything (settings too); otherwise its
  /// groups are added with fresh ids, so importing twice never clashes.
  /// Throws [FormatException] if [json] is not a Quicktasktic backup.
  void importJson(String json, {bool replace = true}) {
    final j = jsonDecode(json);
    if (j is! Map<String, dynamic> || j['app'] != 'quicktasktic') {
      throw FormatException(tr('No es una copia de Quicktasktic', 'Not a Quicktasktic backup'));
    }
    AppStore(file)._apply(j); // throws on a bad backup before anything here changes
    if (replace) {
      _apply(j);
    } else {
      Map<String, dynamic> fresh(Object? t) => {...t as Map<String, dynamic>, 'id': newId()};
      final added = (j['groups'] as List? ?? []).cast<Map<String, dynamic>>();
      final ids = {for (final g in added) g['id']: newId()};
      for (final g in added) {
        groups.add(
          Group.fromJson({
            ...g,
            'id': ids[g['id']],
            'parent': ids[g['parent']],
            for (final key in ['tasks', 'snoozed', 'done', 'trash']) key: (g[key] as List? ?? []).map(fresh).toList(),
          }),
        );
      }
      _tidyParents();
    }
    changed();
    tick();
  }

  void clearAll() {
    groups.clear();
    lastView = null;
    _dropCopies = true;
    changed();
  }
}
