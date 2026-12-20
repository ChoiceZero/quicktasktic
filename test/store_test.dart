import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quicktasktic/l10n.dart';
import 'package:quicktasktic/models.dart';
import 'package:quicktasktic/store.dart';

void main() {
  late Directory dir;
  late AppStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('qtt');
    store = AppStore(File('${dir.path}/data.json'))..language = 'es';
    await store.load(); // first run seeds sample data
  });
  tearDown(() async {
    await store.flush();
    await dir.delete(recursive: true);
  });

  test('link kinds', () {
    expect(linkKindOf('https://www.youtube.com/watch?v=x'), LinkKind.youtube);
    expect(linkKindOf('https://youtu.be/x'), LinkKind.youtube);
    expect(linkKindOf('https://m.youtube.com/x'), LinkKind.youtube);
    expect(linkKindOf('https://notyoutube.com/x'), LinkKind.web);
    expect(linkKindOf(null), LinkKind.none);
    expect(linkKindOf('https://open.spotify.com/track/1'), LinkKind.music);
    expect(linkKindOf('https://github.com/a/b'), LinkKind.github);
    expect(linkKindOf('https://www.google.com/maps/place/x'), LinkKind.maps);
    expect(linkKindOf('https://example.com/menu.PDF'), LinkKind.doc);
    expect(linkKindOf('mailto:ana@example.com'), LinkKind.mail);
    expect(linkKindOf('tel:+34600111222'), LinkKind.phone);
  });

  test('emails and phones become openable links', () {
    expect(normalizeUrl('ana@example.com'), 'mailto:ana@example.com');
    expect(normalizeUrl('+34 600 11 12 22'), 'tel:+34600111222');
    final t = Task.fromInput('Escribir a ana@example.com');
    expect((t.title, t.url, t.kind), ('Escribir a', 'mailto:ana@example.com', LinkKind.mail));
    expect(prettyUrl('mailto:ana@example.com'), 'ana@example.com');
  });

  test('quick add splits url from title', () {
    final a = Task.fromInput('Retro games https://www.romsgames.net/');
    expect((a.title, a.url), ('Retro games', 'https://www.romsgames.net/'));
    final b = Task.fromInput('www.example.com/page');
    expect((b.title, b.url), ('example.com/page', 'https://www.example.com/page'));
    final c = Task.fromInput('  Comprar pan ');
    expect((c.title, c.url), ('Comprar pan', null));
  });

  test('multiline quick add: one task per non-empty line, in order', () {
    final ts = Task.fromLines('Pan\r\n\n  Leche https://a.com/x \n');
    expect(ts.map((t) => (t.title, t.url)), [('Pan', null), ('Leche', 'https://a.com/x')]);
    expect(Task.fromLines(' \n \n'), isEmpty);

    final g = store.groups.first;
    final before = g.tasks.length;
    store.addTasks(g, ts);
    expect(g.tasks.length, before + 2);
    expect(g.tasks.first.title, 'Pan');
    expect(g.tasks[1].title, 'Leche');
  });

  test('setup is pending on first run, persisted, and implied for older files', () async {
    expect(store.setupDone, false);
    store.setupDone = true;
    store.changed();
    await store.flush();
    final again = AppStore(store.file);
    await again.load();
    expect(again.setupDone, true);

    // A file written before the setup page existed has no such key.
    final old = AppStore(File('${dir.path}/old.json'))..setupDone = false;
    old.importJson('{"app":"quicktasktic","settings":{},"groups":[]}');
    expect(old.setupDone, true);
    await old.flush();
  });

  test('complete moves to done, restore brings back, undo index', () {
    final g = store.addGroup('Test', '');
    final t1 = Task.create(title: '1'), t2 = Task.create(title: '2');
    store.addTask(g, t2);
    store.addTask(g, t1); // newest on top: [1, 2]
    store.complete(g, t1);
    expect(g.tasks, [t2]);
    expect(g.done.first, t1);
    expect(t1.done, isTrue);
    store.restore(g, t1, at: 0);
    expect(g.tasks, [t1, t2]);
    expect(g.done, isEmpty);
    expect(t1.done, isFalse);
  });

  test('reorder uses final index; remove returns working undo', () {
    final g = store.addGroup('Test', '');
    for (final n in ['c', 'b', 'a']) {
      store.addTask(g, Task.create(title: n));
    }
    store.reorderTasks(g, 0, 2);
    expect(g.tasks.map((t) => t.title), ['b', 'c', 'a']);
    final undo = store.removeTask(g, g.tasks[1]);
    expect(g.tasks.map((t) => t.title), ['b', 'a']);
    undo();
    expect(g.tasks.map((t) => t.title), ['b', 'c', 'a']);
  });

  test('saves and reloads from disk', () async {
    final g = store.addGroup('Cumple', 'pink');
    store.addTask(g, Task.create(title: 'Tarta', url: 'youtu.be/x', day: DateTime(2026, 12, 24)));
    store.complete(g, g.tasks.first);
    store.themeMode = .light;
    store.changed();
    await store.flush();

    final again = AppStore(store.file);
    await again.load();
    final g2 = again.groups.last;
    expect((g2.name, g2.color), ('Cumple', 'pink'));
    expect(g2.done.single.url, 'https://youtu.be/x');
    expect(g2.done.single.day, DateTime(2026, 12, 24));
    expect(again.themeMode.name, 'light');
  });

  test('corrupt file is kept aside, not overwritten', () async {
    await store.file.writeAsString('{not json');
    final s = AppStore(store.file);
    await s.load();
    expect(s.groups, isEmpty);
    expect(dir.listSync().any((f) => f.path.contains('.corrupt-')), isTrue);
  });

  test('import rejects foreign json and keeps data', () {
    final before = store.groups.length;
    expect(() => store.importJson('{"groups": []}'), throwsFormatException);
    expect(store.groups.length, before);
    final backup = store.exportJson();
    store.clearAll();
    store.importJson(backup);
    expect(store.groups.length, before);
  });

  test('import merge adds groups with fresh ids; group export holds one group', () {
    final g = store.groups.first;
    final one = store.exportJson(only: g);
    store.importJson(one, replace: false);
    final copy = store.groups.last;
    expect(copy.name, g.name);
    expect(copy.id, isNot(g.id));
    expect(copy.tasks.first.id, isNot(g.tasks.first.id));
    expect(copy.tasks.length + copy.done.length, g.tasks.length + g.done.length);
    expect(store.exportMarkdown(only: g), contains('- [x] '));
  });

  test('agenda sorts by day and counts due today', () {
    store.clearAll();
    final g = store.addGroup('G', '');
    final now = DateTime.now();
    store.addTask(g, Task.create(title: 'later', day: now.add(const Duration(days: 3))));
    store.addTask(g, Task.create(title: 'late', day: now.subtract(const Duration(days: 2))));
    store.addTask(g, Task.create(title: 'today', day: now));
    store.addTask(g, Task.create(title: 'none'));
    expect(store.agenda().map((e) => e.$2.title), ['late', 'today', 'later']);
    expect(store.dueTodayCount, 2);
  });

  test('search matches title, link and note; pending before done', () {
    store.clearAll();
    final g = store.addGroup('G', 'blue');
    final a = Task.create(title: 'Tarta de queso'), b = Task.create(title: 'Vídeo', url: 'https://youtu.be/TARTA');
    final c = Task.create(title: 'Otra', note: 'sin coincidencia');
    for (final t in [a, b, c]) {
      store.addTask(g, t);
    }
    store.complete(g, a);
    expect(store.search('tarta').map((e) => e.$2), [b, a]);
    expect(store.search('zzz'), isEmpty);
  });

  test('day labels', () {
    final now = DateTime(2026, 12, 18);
    expect(dayLabel(DateTime(2026, 12, 18, 15), now: now), 'Hoy');
    expect(dayLabel(DateTime(2026, 12, 19), now: now), 'Mañana');
    expect(dayLabel(DateTime(2026, 12, 21), now: now), 'lunes 21 dic');
    expect(dayLabel(DateTime(2027, 1, 4), now: now), 'lunes 4 ene 2027');
    lang = 'en';
    addTearDown(() => lang = 'es');
    expect(dayLabel(DateTime(2026, 12, 19), now: now), 'Tomorrow');
    expect(dayLabel(DateTime(2026, 12, 21), now: now), 'Monday, Dec 21');
    expect(monthYear(now), 'December 2026');
  });
}
