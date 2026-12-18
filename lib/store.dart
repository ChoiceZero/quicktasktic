import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// Special view id for the agenda (tasks by day), next to the group ids.
const agendaView = '_agenda';

/// All app state. Saved to one JSON file on this device; nothing leaves it.
class AppStore extends ChangeNotifier {
  AppStore(this.file);

  final File file;
  final List<Group> groups = [];

  ThemeMode themeMode = ThemeMode.dark;
  bool openLinksOnTap = true;
  bool confirmDelete = false;
  bool showCompleted = false;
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
    openLinksOnTap = s['openLinksOnTap'] as bool? ?? true;
    confirmDelete = s['confirmDelete'] as bool? ?? false;
    showCompleted = s['showCompleted'] as bool? ?? false;
    lastView = s['lastView'] as String?;
  }

  Map<String, dynamic> toJson() => {
        'app': 'quicktasktic',
        'version': 1,
        'settings': {
          'themeMode': themeMode.name,
          'openLinksOnTap': openLinksOnTap,
          'confirmDelete': confirmDelete,
          'showCompleted': showCompleted,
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

  void _seed() {
    final welcome = Group(id: newId(), name: 'Primeros pasos', color: 'blue', tasks: [
      Task.create(title: 'Pega un enlace en la barra de arriba para crear una tarea'),
      Task.create(title: 'Vídeo para ver luego', url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
      Task.create(title: 'Repositorio del proyecto', url: 'https://github.com/ChoiceZero/quicktasktic'),
      Task.create(title: 'Arrastra las tarjetas para ordenarlas', day: DateTime.now()),
    ]);
    final done = Task.create(title: 'Marca una tarea como hecha: baja a Completadas');
    done.doneAt = DateTime.now();
    welcome.done.add(done);
    groups.addAll([
      welcome,
      Group(id: newId(), name: 'Cumpleaños', color: 'pink', tasks: [
        Task.create(title: 'Comprar la tarta', day: DateTime.now().add(const Duration(days: 1))),
        Task.create(title: 'Enviar invitaciones'),
      ]),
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
    bool hit(Task t) => '${t.title}\n${t.url ?? ''}\n${t.note}'.toLowerCase().contains(q);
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

  String exportJson() => const JsonEncoder.withIndent(' ').convert(toJson());

  /// Replaces everything with a backup. Throws if [json] is not a valid backup.
  void importJson(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    if (j['app'] != 'quicktasktic') throw const FormatException('No es una copia de Quicktasktic');
    _apply(j);
    changed();
  }

  void clearAll() {
    groups.clear();
    lastView = null;
    changed();
  }
}
