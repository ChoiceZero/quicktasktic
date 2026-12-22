import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'models.dart';

/// Special view id for the agenda (tasks by day), next to the group ids.
const agendaView = '_agenda';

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

  /// Days a task stays in the trash; 0 keeps it until deleted by hand.
  int trashDays = 30;

  /// False only on a fresh install until the first-run setup page is finished;
  /// files from before the setup page existed count as done.
  bool setupDone = true;
  String? lastView;

  Future<void> _pending = Future.value();

  Future<void> load() async {
    if (!await file.exists()) {
      _seed();
      await _save();
      return;
    }
    try {
      _apply(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      // Keep the unreadable file instead of overwriting the user's data.
      await file.rename('${file.path}.corrupt-${DateTime.now().millisecondsSinceEpoch}');
      groups.clear();
      return;
    }
    tick();
  }

  void _apply(Map<String, dynamic> j) {
    final s = (j['settings'] as Map<String, dynamic>?) ?? {};
    final parsed = [for (final g in (j['groups'] as List? ?? [])) Group.fromJson(g as Map<String, dynamic>)];
    groups
      ..clear()
      ..addAll(parsed);
    themeMode = ThemeMode.values.asNameMap()[s['themeMode']] ?? ThemeMode.dark;
    language = s['language'] as String? ?? 'system';
    openLinksOnTap = s['openLinksOnTap'] as bool? ?? true;
    confirmDelete = s['confirmDelete'] as bool? ?? false;
    showCompleted = s['showCompleted'] as bool? ?? false;
    showSnoozed = s['showSnoozed'] as bool? ?? false;
    showTrash = s['showTrash'] as bool? ?? false;
    trashDays = max(0, (s['trashDays'] as num?)?.toInt() ?? 30);
    setupDone = s['setupDone'] as bool? ?? true;
    lastView = s['lastView'] as String?;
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
    await tmp.rename(file.path);
  });

  /// Call after mutating any group, task or setting.
  void changed() {
    notifyListeners();
    _save().catchError((Object e) => debugPrint('Quicktasktic: save failed: $e'));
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

  Group addGroup(String name, String color) {
    final g = Group(id: newId(), name: name, color: color);
    groups.add(g);
    changed();
    return g;
  }

  void removeGroup(Group g) {
    groups.remove(g);
    changed();
  }

  /// [to] is the final index (as given by `onReorderItem`).
  void reorderGroups(int from, int to) {
    groups.insert(to, groups.removeAt(from));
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

  /// Snoozing without a chosen time wakes the task the next morning.
  static DateTime defaultWake([DateTime? now]) {
    final d = now ?? DateTime.now();
    return DateTime(d.year, d.month, d.day + 1, 9);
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
  List<(Group, Task)> agenda() => [
    for (final g in groups)
      for (final t in g.tasks)
        if (t.day != null) (g, t),
  ]..sort((a, b) => a.$2.day!.compareTo(b.$2.day!));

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
    final tomorrow = dateOnly(DateTime.now()).add(const Duration(days: 1));
    return agenda().where((e) => e.$2.day!.isBefore(tomorrow)).length;
  }

  /// Full backup, or just [only] (its file still imports like a backup).
  String exportJson({Group? only}) {
    final j = toJson();
    // A single group is for sharing: its deleted tasks stay here.
    if (only != null) j['groups'] = [only.toJson()..remove('trash')];
    return const JsonEncoder.withIndent(' ').convert(j);
  }

  /// Readable checklist of every group (or just [only]), for notes apps.
  String exportMarkdown({Group? only}) {
    final b = StringBuffer();
    for (final g in only == null ? groups : [only]) {
      b.writeln('## ${g.name}\n');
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
      for (final g in (j['groups'] as List? ?? []).cast<Map<String, dynamic>>()) {
        groups.add(
          Group.fromJson({
            ...g,
            'id': newId(),
            for (final key in ['tasks', 'snoozed', 'done', 'trash']) key: (g[key] as List? ?? []).map(fresh).toList(),
          }),
        );
      }
    }
    changed();
    tick();
  }

  void clearAll() {
    groups.clear();
    lastView = null;
    changed();
  }
}
