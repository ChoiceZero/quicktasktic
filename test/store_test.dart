import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quicktasktic/l10n.dart';
import 'package:quicktasktic/models.dart';
import 'package:quicktasktic/store.dart';
import 'package:quicktasktic/theme.dart';
import 'package:flutter/painting.dart';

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

  test('place persists, is searchable and exported', () async {
    final g = store.addGroup('Viaje', 'teal');
    store.addTask(g, Task.create(title: 'Cena', place: 'Calle Mayor 3'));
    expect(Task.fromJson(g.tasks.first.toJson()).place, 'Calle Mayor 3');
    expect(store.search('mayor').single.$2.title, 'Cena');
    expect(store.exportMarkdown(only: g), contains('Cena · 📍 Calle Mayor 3'));
  });

  test('progress persists, defaults to 0 and is clamped', () {
    final t = Task.create(title: 'Pintar', progress: 40);
    expect(Task.fromJson(t.toJson()).progress, 40);
    expect(Task.create(title: 'x').toJson().containsKey('progress'), false);
    final j = t.toJson()..['progress'] = 250;
    expect(Task.fromJson(j).progress, 100);
    final g = store.addGroup('G', 'teal');
    store.addTask(g, t);
    expect(store.exportMarkdown(only: g), contains('Pintar · 40%'));
  });

  test('highlightLinks colours only links, emails and phones in text', () {
    const link = TextStyle(color: Color(0xFF0000FF));
    final span = highlightLinks('ver https://a.com/x o a@b.co ya', const TextStyle(), link);
    final parts = span.children!.cast<TextSpan>();
    expect(parts.map((t) => t.text), ['ver ', 'https://a.com/x', ' o ', 'a@b.co', ' ya']);
    expect(parts.map((t) => t.style == link), [false, true, false, true, false]);
    expect(span.toPlainText(), 'ver https://a.com/x o a@b.co ya');
  });

  test('complete moves to done, restore brings back, undo index', () {
    final g = store.addGroup('Test', '');
    final t1 = Task.create(title: '1'), t2 = Task.create(title: '2');
    store.addTask(g, t2);
    store.addTask(g, t1); // newest on top: [1, 2]
    store.move(g, t1, Section.done);
    expect(g.tasks, [t2]);
    expect(g.done.first, t1);
    expect(t1.done, isTrue);
    store.move(g, t1, Section.pending, at: 0);
    expect(g.tasks, [t1, t2]);
    expect(g.done, isEmpty);
    expect(t1.done, isFalse);
  });

  test('reorder uses final index; remove returns working undo', () {
    final g = store.addGroup('Test', '');
    for (final n in ['c', 'b', 'a']) {
      store.addTask(g, Task.create(title: n));
    }
    store.move(g, g.tasks[0], Section.pending, at: 2);
    expect(g.tasks.map((t) => t.title), ['b', 'c', 'a']);
    final undo = store.removeTask(g, g.tasks[1]);
    expect(g.tasks.map((t) => t.title), ['b', 'a']);
    undo();
    expect(g.tasks.map((t) => t.title), ['b', 'c', 'a']);
  });

  test('saves and reloads from disk', () async {
    final g = store.addGroup('Cumple', 'pink');
    store.addTask(g, Task.create(title: 'Tarta', url: 'youtu.be/x', day: DateTime(2026, 12, 24)));
    store.move(g, g.tasks.first, Section.done);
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

  test('a backup that fails half way through changes nothing', () {
    final before = store.exportJson();
    expect(() => store.importJson('{"app":"quicktasktic","settings":{"trashDays":1,"setupDone":"yes"},"groups":[]}'), throwsA(isA<TypeError>()));
    expect(store.exportJson(), before);
    // "Add" too: a bad second group must not leave the first one behind.
    final half = '{"app":"quicktasktic","groups":[{"id":"a","name":"ok"},{"id":"b"}]}';
    expect(() => store.importJson(half, replace: false), throwsA(isA<TypeError>()));
    expect(store.exportJson(), before);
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
    store.move(g, a, Section.done);
    expect(store.search('tarta').map((e) => e.$2), [b, a]);
    expect(store.search('zzz'), isEmpty);
  });

  test('trash and snooze: move, undo, persist', () async {
    final g = store.addGroup('G', 'blue');
    final a = Task.create(title: 'a'), b = Task.create(title: 'zzb');
    store.addTask(g, b);
    store.addTask(g, a);

    store.move(g, a, Section.snoozed);
    expect((a.snoozed, a.wakeAt), (true, store.defaultWake()));
    final wake = a.wakeAt = DateTime(2030);
    final undo = store.move(g, a, Section.done);
    expect((a.done, a.snoozed, a.wakeAt), (true, false, null));
    undo(); // back to snoozed with its own wake time
    expect((g.sectionOf(a), a.wakeAt, a.done), (Section.snoozed, wake, false));

    // The trash remembers where it came from.
    store.move(g, b, Section.done);
    final doneAt = b.doneAt;
    store.move(g, b, Section.trash);
    expect((g.sectionOf(b), b.doneAt, b.deletedAt != null), (Section.trash, doneAt, true));
    expect(store.search('zzb'), isEmpty);
    expect(store.exportMarkdown(only: g), isNot(contains('zzb')));
    expect(store.exportJson(only: g), isNot(contains(b.id)));
    expect(store.exportJson(), contains(b.id));

    await store.flush();
    final again = AppStore(store.file);
    await again.load();
    final g2 = again.groups.last;
    expect((g2.snoozed.single.wakeAt, g2.snoozed.single.snoozed, g2.trash.single.title), (wake, true, 'zzb'));

    store.importJson(store.exportJson(), replace: false);
    final copy = store.groups.last;
    expect((copy.snoozed.length, copy.trash.length), (1, 1));
    expect(copy.trash.single.id, isNot(b.id));
  });

  test('dropping into snoozed never keeps a wake time that already passed', () {
    final g = store.addGroup('G', 'blue');
    final t = Task.create(title: 'x');
    store.addTask(g, t);
    store.move(g, t, Section.snoozed);
    t.wakeAt = DateTime(2000); // expired while it sat in the trash
    store.move(g, t, Section.trash);
    store.move(g, t, Section.snoozed);
    store.tick();
    expect((g.sectionOf(t), t.wakeAt), (Section.snoozed, store.defaultWake()));
  });

  test('tick wakes due snoozed tasks and empties expired trash', () {
    final g = store.addGroup('G', 'blue');
    final timed = Task.create(title: 'timed'), forever = Task.create(title: 'forever'), gone = Task.create(title: 'gone');
    for (final t in [forever, timed, gone]) {
      store.addTask(g, t);
    }
    store.move(g, timed, Section.snoozed);
    store.move(g, forever, Section.snoozed);
    forever.wakeAt = null;
    store.move(g, gone, Section.trash);
    final now = DateTime.now();

    store.tick(now: now);
    expect((g.snoozed.length, g.trash.length), (2, 1));

    store.trashDays = 0; // never
    store.tick(now: now.add(const Duration(days: 400)));
    expect(g.tasks, [timed]);
    expect((timed.snoozed, timed.wakeAt), (false, null));
    expect(g.snoozed, [forever]);
    expect(g.trash, [gone]);

    store.trashDays = 7;
    store.tick(now: now.add(const Duration(days: 8)));
    expect(g.trash, isEmpty);
    expect(g.sectionOf(gone), null);
  });

  test('priority and optional persist, export and filter', () {
    final t = Task.create(title: 'Globos', priority: Priority.high, optional: true, day: DateTime(2026, 12, 24));
    final back = Task.fromJson(t.toJson());
    expect((back.priority, back.optional), (Priority.high, true));
    expect(Task.create(title: 'x').toJson().keys, isNot(anyOf(contains('priority'), contains('optional'))));
    expect(Task.fromJson(t.toJson()..['priority'] = 'urgent').priority, null);
    final g = store.addGroup('G', 'teal');
    store.addTask(g, t);
    expect(store.exportMarkdown(only: g), contains('prioridad alta · opcional'));

    expect(matchesFilters(t, {}), true);
    expect(matchesFilters(t, {TaskFilter.low, TaskFilter.high}), true); // either priority
    expect(matchesFilters(t, {TaskFilter.low}), false);
    expect(matchesFilters(t, {TaskFilter.high, TaskFilter.required}), false); // different attributes: all
    expect(matchesFilters(t, {TaskFilter.day, TaskFilter.optional}), true);
    expect(matchesFilters(t, {TaskFilter.day, TaskFilter.link}), false);
  });

  test('default snooze time follows the setting and persists', () async {
    final now = DateTime(2026, 12, 22, 16);
    expect(store.defaultWake(now), DateTime(2026, 12, 23, 9));
    store.snoozeHours = 3;
    expect(store.defaultWake(now), DateTime(2026, 12, 22, 19));
    store.changed();
    await store.flush();
    final again = AppStore(store.file);
    await again.load();
    expect(again.snoozeHours, 3);
  });

  test('subgroups: tree, path, reorder among siblings, export, import and delete', () async {
    store.clearAll();
    final a = store.addGroup('A', 'blue'), b = store.addGroup('B', 'blue');
    final a1 = store.addGroup('a1', 'blue', parent: a.id), a2 = store.addGroup('a2', 'blue', parent: a.id);
    final deep = store.addGroup('deep', 'blue', parent: a1.id);
    expect(store.tree().map((e) => (e.$1.name, e.$2)), [('A', 0), ('a1', 1), ('deep', 2), ('a2', 1), ('B', 0)]);
    expect(store.path(deep).map((g) => g.name), ['A', 'a1', 'deep']);
    expect(store.exportMarkdown(only: a1), allOf(contains('## a1'), contains('### deep'), isNot(contains('a2'))));

    store.reorderGroups(3, 1); // a2 above a1
    expect(store.tree().map((e) => e.$1.name), ['A', 'a2', 'a1', 'deep', 'B']);
    store.reorderGroups(0, 4); // A after B, with everything inside
    expect(store.tree().map((e) => e.$1.name), ['B', 'A', 'a2', 'a1', 'deep']);

    final one = store.exportJson(only: a1);
    store.importJson(one, replace: false);
    final copy = store.groups.last;
    expect((copy.name, copy.parent, store.groups[store.groups.length - 2].parent), ('deep', store.groups[store.groups.length - 2].id, null));

    await store.flush();
    final again = AppStore(store.file);
    await again.load();
    expect(again.path(again.groupById(deep.id)!).length, 3);

    store.removeGroup(a);
    expect(store.tree().map((e) => e.$1.name), ['B', 'a1', 'deep']);
    expect([a2, deep].any(store.groups.contains), false);
    expect(b, store.tree().first.$1);
  });

  test('a missing parent or a loop never hides a group', () {
    store.importJson(
      '{"app":"quicktasktic","groups":[{"id":"x","name":"x","parent":"y"},{"id":"y","name":"y","parent":"x"},{"id":"z","name":"z","parent":"gone"}]}',
    );
    expect(store.tree().length, 3);
  });

  test('subgroups deeper than the limit move up, also when adding a backup', () {
    final deep =
        '{"app":"quicktasktic","groups":[{"id":"a","name":"a"},{"id":"b","name":"b","parent":"a"},'
        '{"id":"c","name":"c","parent":"b"},{"id":"d","name":"d","parent":"c"},{"id":"e","name":"e","parent":"d"}]}';
    for (final replace in [true, false]) {
      store.clearAll();
      store.importJson(deep, replace: replace);
      expect(store.tree().map((x) => (x.$1.name, x.$2)), [('a', 0), ('b', 1), ('c', 2), ('d', 2), ('e', 2)]);
    }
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

  test('day labels count calendar days, also across clock changes', () {
    // Fails only in a time zone with daylight saving, e.g. TZ=Europe/Madrid.
    for (var d = 1; d <= 365; d++) {
      expect(dayLabel(DateTime(2027, 1, d + 1), now: DateTime(2027, 1, d)), 'Mañana');
    }
  });

  test('quick add leaves the sentence around a link clean', () {
    (String, String?) add(String s) {
      final t = Task.fromInput(s);
      return (t.title, t.url);
    }

    expect(add('Leer https://a.com/x.'), ('Leer', 'https://a.com/x'));
    expect(add('Leer (https://a.com/x) hoy'), ('Leer hoy', 'https://a.com/x'));
    expect(add('Ver https://es.wikipedia.org/wiki/Foo_(bar)'), ('Ver', 'https://es.wikipedia.org/wiki/Foo_(bar)'));
    expect(add('Escribir a ana@example.com.'), ('Escribir a', 'mailto:ana@example.com'));
    expect(add('Reservar hotel:Ritz'), ('Reservar hotel:Ritz', null));
  });

  test('a pasted phone number becomes a phone card; dates and short numbers do not', () {
    final t = Task.fromInput('+34 600 11 12 22');
    expect((t.title, t.url, shownUrl(t.url!)), ('+34 600 11 12 22', 'tel:+34600111222', '+34600111222'));
    for (final s in ['2026-12-26', '26.12.2026 - 27.12.2026', '123456']) {
      expect(Task.fromInput(s).url, null, reason: s);
    }
  });

  test('an unreadable file and a failed save are reported, until a save works', () async {
    await store.file.writeAsString('{nope');
    final s = AppStore(store.file);
    await s.load();
    expect(s.problem.value, StoreProblem.unreadable);

    final blocked = Directory('${store.file.parent.path}/taken');
    await blocked.create();
    final b = AppStore(File(blocked.path)); // a folder where the file should go
    b.changed();
    await expectLater(b.flush(), throwsA(isA<FileSystemException>()));
    expect(b.problem.value, StoreProblem.unsaved);
    await blocked.delete();
    b.changed();
    await b.flush();
    await pumpEventQueue();
    expect(b.problem.value, null);
  });

  test('a damaged file that cannot be moved aside is never overwritten', () async {
    await store.file.writeAsString('{damaged');
    await Process.run('chmod', ['555', dir.path]); // the folder is read-only: no rename
    final s = AppStore(store.file);
    await s.load();
    expect(s.problem.value, StoreProblem.unreadable);
    s.changed();
    await expectLater(s.flush(), throwsA(isA<FileSystemException>()));
    expect(await store.file.readAsString(), '{damaged');

    await Process.run('chmod', ['755', dir.path]);
    s.changed();
    await s.flush();
    final aside = dir.listSync().singleWhere((f) => f.path.contains('.corrupt-')) as File;
    expect(await aside.readAsString(), '{damaged');
    expect(await store.file.readAsString(), s.exportJson());

    // "Delete all data" means the damaged copy too.
    s.clearAll();
    await s.flush();
    expect(dir.listSync().map((f) => f.path), [store.file.path]);
  });

  test('the app still opens when the first save fails', () async {
    final s = AppStore(File('${store.file.path}/x/data.json')); // inside a file: cannot be created
    await s.load();
    await pumpEventQueue();
    expect((s.groups.isNotEmpty, s.problem.value), (true, StoreProblem.unsaved));
  });

  test('tasks of the same day keep their order in a long agenda', () {
    store.clearAll();
    final g = store.addGroup('G', 'blue');
    store.addTasks(g, [for (var i = 0; i < 40; i++) Task.create(title: '$i', day: DateTime(2026, 12, 24))]);
    expect(store.agenda().map((e) => e.$2), g.tasks);
  });

  test('an IP address is not a phone number', () {
    expect(normalizeUrl('192.168.1.10'), 'https://192.168.1.10');
    expect(Task.fromInput('192.168.1.10').url, null);
    expect(normalizeUrl('600.11.12.22'), 'tel:600111222');
  });

  test('quick add only drops the brackets around the link', () {
    expect(Task.fromInput('Arreglar main() https://a.com/x').title, 'Arreglar main()');
    expect(Task.fromInput('Leer ( https://a.com/x ).').title, 'Leer');
  });

  test('quick add drops angle and square brackets and quotes around the link', () {
    (String, String?) add(String s) {
      final t = Task.fromInput(s);
      return (t.title, t.url);
    }

    expect(add('Ana López <ana@example.com>'), ('Ana López', 'mailto:ana@example.com'));
    expect(add('Ver <https://a.com/x> hoy'), ('Ver hoy', 'https://a.com/x'));
    expect(add('<https://a.com/x>'), ('a.com/x', 'https://a.com/x'));
    expect(add('Leer [https://a.com/x] hoy'), ('Leer hoy', 'https://a.com/x'));
    expect(add('Leer «https://a.com/x»'), ('Leer', 'https://a.com/x'));
  });

  test('a long word without spaces does not freeze the link search', () {
    final w = Stopwatch()..start();
    expect(linkMatches('a' * 50000), isEmpty);
    expect(w.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
