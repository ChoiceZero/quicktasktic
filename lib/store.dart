import 'dart:convert';
import 'dart:io';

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
    }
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

  void addTask(Group g, Task t) {
    g.tasks.insert(0, t);
    changed();
  }

  /// Adds [ts] on top, keeping their order (first line ends up first).
  void addTasks(Group g, List<Task> ts) {
    g.tasks.insertAll(0, ts);
    changed();
  }

  void reorderTasks(Group g, int from, int to) {
    g.tasks.insert(to, g.tasks.removeAt(from));
    changed();
  }

  void complete(Group g, Task t) {
    g.tasks.remove(t);
    t.doneAt = DateTime.now();
    g.done.insert(0, t);
    changed();
  }

  /// Un-archive: back to the end of the pending list, or to [at].
  void restore(Group g, Task t, {int? at}) {
    g.done.remove(t);
    t.doneAt = null;
    g.tasks.insert((at ?? g.tasks.length).clamp(0, g.tasks.length), t);
    changed();
  }

  /// Removes [t]; returns a callback that puts it back where it was.
  VoidCallback removeTask(Group g, Task t) {
    final list = t.done ? g.done : g.tasks;
    final i = list.indexOf(t);
    list.removeAt(i);
    changed();
    return () {
      list.insert(i.clamp(0, list.length), t);
      changed();
    };
  }

  /// Pending tasks that have a day, soonest first.
  List<(Group, Task)> agenda() => [
    for (final g in groups)
      for (final t in g.tasks)
        if (t.day != null) (g, t),
  ]..sort((a, b) => a.$2.day!.compareTo(b.$2.day!));

  /// Tasks whose title, link or note contain [query] (any case), pending first.
  List<(Group, Task)> search(String query) {
    final q = query.trim().toLowerCase();
    bool hit(Task t) => '${t.title}\n${t.url ?? ''}\n${t.place ?? ''}\n${t.note}'.toLowerCase().contains(q);
    return [
      for (final g in groups)
        for (final t in g.tasks)
          if (hit(t)) (g, t),
      for (final g in groups)
        for (final t in g.done)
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
    if (only != null) j['groups'] = [only.toJson()];
    return const JsonEncoder.withIndent(' ').convert(j);
  }

  /// Readable checklist of every group (or just [only]), for notes apps.
  String exportMarkdown({Group? only}) {
    final b = StringBuffer();
    for (final g in only == null ? groups : [only]) {
      b.writeln('## ${g.name}\n');
      for (final t in [...g.tasks, ...g.done]) {
        final title = t.url == null ? t.title : '[${t.title}](${t.url})';
        final day = t.day == null ? '' : ' · ${t.day!.toIso8601String().substring(0, 10)}';
        final place = t.place == null ? '' : ' · 📍 ${t.place}';
        final progress = t.progress > 0 ? ' · ${t.progress}%' : '';
        b.writeln('- [${t.done ? 'x' : ' '}] $title$day$place$progress');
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
    if (replace) {
      _apply(j);
    } else {
      Map<String, dynamic> fresh(Object? t) => {...t as Map<String, dynamic>, 'id': newId()};
      for (final g in (j['groups'] as List? ?? []).cast<Map<String, dynamic>>()) {
        groups.add(
          Group.fromJson({
            ...g,
            'id': newId(),
            'tasks': (g['tasks'] as List? ?? []).map(fresh).toList(),
            'done': (g['done'] as List? ?? []).map(fresh).toList(),
          }),
        );
      }
    }
    changed();
  }

  void clearAll() {
    groups.clear();
    lastView = null;
    changed();
  }
}
