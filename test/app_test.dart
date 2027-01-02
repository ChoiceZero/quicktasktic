import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quicktasktic/main.dart';
import 'package:quicktasktic/models.dart' show Priority, Section, Task, dateOnly;
import 'package:quicktasktic/store.dart';
import 'package:quicktasktic/task_card.dart';

/// Edit lives in the card's three-dot menu.
Future<void> openEditor(WidgetTester tester, Finder menu) async {
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Editar'));
  await tester.pumpAndSettle();
}

void main() {
  late Directory dir;
  late AppStore store;

  // Real async zone: file IO here would deadlock inside testWidgets' fake zone.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('qtt');
    store = AppStore(File('${dir.path}/data.json'))..language = 'es';
    await store.load();
    store.setupDone = true; // the setup page has its own test
  });
  // Not store.flush(): saves queued in the fake zone never resolve after the test.
  tearDown(() => dir.delete(recursive: true));

  testWidgets('quick add, complete and un-archive a task', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    expect(find.text('Primeros pasos'), findsWidgets);

    await tester.enterText(find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace'), 'Ver trailer https://youtu.be/abc');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('Ver trailer'), findsOneWidget);
    expect(find.text('https://youtu.be/abc'), findsOneWidget);

    // Complete it: it leaves the pending list (completed section starts collapsed).
    final card = find.ancestor(of: find.text('Ver trailer'), matching: find.byType(TaskCard));
    await tester.tap(find.descendant(of: card, matching: find.byTooltip('Completar')));
    await tester.pump();
    expect(find.text('Ver trailer'), findsOneWidget); // still fading out
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Ver trailer'), findsNothing);
    expect(find.text('2'), findsWidgets); // completed counter

    // Expand completed and un-archive.
    await tester.tap(find.text('Completadas'));
    await tester.pump();
    expect(find.text('Ver trailer'), findsOneWidget);
    final doneCard = find.ancestor(of: find.text('Ver trailer'), matching: find.byType(TaskCard));
    await tester.tap(find.descendant(of: doneCard, matching: find.byTooltip('Desarchivar')).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.groups.first.tasks.last.title, 'Ver trailer');
  });

  testWidgets('tapping a task without a link copies its title', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await tester.enterText(find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace'), 'Comprar pan');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.tap(find.text('Comprar pan'));
    await tester.pump();
    expect(copied, 'Comprar pan');
    expect(find.text('Copiado'), findsOneWidget);
  });

  testWidgets('long note unfolds; language switch relabels the UI', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await tester.tap(find.text('Ver más'));
    await tester.pumpAndSettle();
    expect(find.text('Ver menos'), findsOneWidget);

    store.language = 'en';
    store.changed();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Add a task or paste a link'), findsOneWidget);
    expect(find.text('Show more'), findsOneWidget);
  });

  testWidgets('multiline input: Shift+Enter keeps typing, Enter adds one task per line', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final field = find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace');
    await tester.enterText(field, 'Uno\nDos\n\nTres https://youtu.be/abc');
    await tester.pump();
    final before = store.groups.first.tasks.length;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(store.groups.first.tasks.length, before); // Shift+Enter adds nothing

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final tasks = store.groups.first.tasks;
    expect(tasks.length, before + 3);
    expect(tasks.take(3).map((t) => t.title), ['Uno', 'Dos', 'Tres']);
    expect(tasks[2].url, 'https://youtu.be/abc');
    expect(find.text('3 tareas añadidas'), findsOneWidget);
  });

  testWidgets('first run shows the setup page once; tutorial steps through', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.setupDone = false;

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await tester.pumpAndSettle();
    expect(find.text('Te damos la bienvenida a Quicktasktic'), findsOneWidget);
    expect(store.setupDone, true);

    await tester.tap(find.text('Ver el tutorial'));
    await tester.pumpAndSettle();
    expect(find.text('Añade tareas al instante'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Varias a la vez'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    expect(find.text('Primeros pasos'), findsWidgets);
    expect(find.text('Tutorial'), findsNothing);
  });

  testWidgets('setup page "Get started" closes it and does not come back', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.setupDone = false;

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();
    expect(find.text('Te damos la bienvenida a Quicktasktic'), findsNothing);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await tester.pumpAndSettle();
    expect(find.text('Te damos la bienvenida a Quicktasktic'), findsNothing);
  });

  testWidgets('the input adds directly; the settings button opens the new task dialog', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));

    // The typed line sits centered in the bar, not pushed to its top edge.
    final field = find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace');
    final bar = tester.getRect(find.byKey(const ValueKey('add-bar')));
    final editable = tester.getRect(find.descendant(of: field, matching: find.byType(EditableText)));
    expect((editable.center.dy - bar.center.dy).abs(), lessThan(1.0));

    // Settings opens the full editor with the typed task, and Add creates it with them.
    await tester.enterText(find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace'), 'Cena https://example.com/menu');
    await tester.tap(find.byTooltip('Ajustes de la nueva tarea'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva tarea'), findsOneWidget);
    await tester.tap(find.text('Asignar a un día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACEPTAR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir'));
    await tester.pumpAndSettle();

    final t = store.groups.first.tasks.first;
    expect((t.title, t.url, t.day), ('Cena', 'https://example.com/menu', dateOnly(DateTime.now())));
    expect(find.byType(InputChip), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);

    // Enter and the add button just add the task, with no dialog in between.
    await tester.enterText(find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace'), 'Directa');
    await tester.pump();
    await tester.tap(find.byTooltip('Añadir'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(store.groups.first.tasks.first.title, 'Directa');

    t.place = 'Calle Mayor 3';
    store.changed();
    await tester.pump();
    expect(find.text('Calle Mayor 3'), findsOneWidget);
  });

  /// Drags a card by its handle (wide) onto whatever [target] finds once the drag has started.
  Future<void> dragTo(WidgetTester tester, String title, Finder target) async {
    final card = find.ancestor(of: find.text(title), matching: find.byType(TaskCard));
    final gesture = await tester.startGesture(tester.getCenter(find.descendant(of: card, matching: find.byIcon(Icons.drag_indicator))));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(target));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('cards drag between pending, snoozed, completed and trash', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final g = store.groups.first;
    final t = g.tasks.first;
    expect(find.text('Papelera'), findsNothing); // empty sections stay out of the way

    await dragTo(tester, t.title, find.text('Papelera'));
    expect(g.sectionOf(t), Section.trash);
    await tester.tap(find.text('Papelera'));
    await tester.pumpAndSettle();
    expect(find.text('Se borra en 30 días'), findsOneWidget);

    await dragTo(tester, t.title, find.text('Pospuestas'));
    expect(g.sectionOf(t), Section.snoozed);
    await tester.tap(find.text('Pospuestas'));
    await tester.pumpAndSettle();

    await dragTo(tester, t.title, find.text('Completadas'));
    expect((g.sectionOf(t), t.snoozed), (Section.done, false));
    await tester.tap(find.text('Completadas'));
    await tester.pumpAndSettle();

    await dragTo(tester, t.title, find.text('Suelta aquí para dejarla pendiente'));
    expect((g.sectionOf(t), g.tasks.last, t.done), (Section.pending, t, false));

    // Onto a card: takes its place.
    final first = g.tasks.first;
    await dragTo(tester, t.title, find.text(first.title));
    expect(g.tasks.first, t);
    await dragTo(tester, t.title, find.text(first.title));
    expect(g.tasks.indexOf(t), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('holding a drag at the bottom edge keeps scrolling to the end', (tester) async {
    tester.view.physicalSize = const Size(1200, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final scroll = tester.widget<CustomScrollView>(find.byType(CustomScrollView).last).controller!; // first: sidebar
    final gesture = await tester.startGesture(tester.getCenter(find.byIcon(Icons.drag_indicator).first));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(const Offset(700, 495));
    await tester.pumpAndSettle();
    expect(scroll.offset, scroll.position.maxScrollExtent);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a drag survives its card scrolling far out of view', (tester) async {
    tester.view.physicalSize = const Size(1200, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final g = store.groups.first;
    g.tasks.addAll([for (var i = 0; i < 40; i++) Task.create(title: 'n$i')]);
    final t = g.tasks.first;
    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final gesture = await tester.startGesture(tester.getCenter(find.byIcon(Icons.drag_indicator).first));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(const Offset(700, 495));
    await tester.pumpAndSettle();
    expect(find.text(t.title), findsOneWidget); // only the drag preview: the card itself is gone
    await gesture.moveTo(tester.getCenter(find.text('Papelera')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(g.sectionOf(t), Section.trash);
    expect(find.text('Pospuestas'), findsNothing); // drag state cleared: empty sections hide again
  });

  testWidgets('dragging to the trash asks first when the setting is on', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.confirmDelete = true;

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final g = store.groups.first;
    final t = g.tasks.first;
    await dragTo(tester, t.title, find.text('Papelera'));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(g.sectionOf(t), Section.pending);

    await dragTo(tester, t.title, find.text('Papelera'));
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();
    expect(g.sectionOf(t), Section.trash);
  });

  testWidgets('phones drag with a long press', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final g = store.groups.first;
    final t = g.tasks.first;
    final gesture = await tester.startGesture(tester.getCenter(find.text(t.title)));
    await tester.pump(const Duration(seconds: 1));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('Papelera')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(g.sectionOf(t), Section.trash);
  });

  testWidgets('delete goes to the trash; restore and delete for good from there', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final g = store.groups.first;
    final t = g.tasks.first;
    await tester.tap(find.byTooltip('Eliminar').first);
    await tester.pumpAndSettle();
    expect(g.trash, [t]);

    await tester.tap(find.text('Papelera'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Restaurar'));
    await tester.pumpAndSettle();
    expect(g.tasks.last, t);

    await tester.tap(
      find.descendant(
        of: find.ancestor(of: find.text(t.title), matching: find.byType(TaskCard)),
        matching: find.byTooltip('Eliminar'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar para siempre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar')); // asks even with the setting off
    await tester.pumpAndSettle();
    expect(g.sectionOf(t), Section.trash);
    await tester.tap(find.byTooltip('Eliminar para siempre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();
    expect(g.sectionOf(t), null);
  });

  testWidgets('snooze from the editor, with and without coming back', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final g = store.groups.first;
    final t = g.tasks.first;
    await openEditor(tester, find.byTooltip('Más').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Posponer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver a mostrar automáticamente')); // off: stays until moved
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((g.sectionOf(t), t.wakeAt), (Section.snoozed, null));

    await tester.tap(find.text('Pospuestas'));
    await tester.pumpAndSettle();
    final card = find.ancestor(of: find.text(t.title), matching: find.byType(TaskCard));
    await openEditor(tester, find.descendant(of: card, matching: find.byTooltip('Más')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Posponer'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((g.sectionOf(t), g.tasks.first), (Section.pending, t));
  });

  testWidgets('saving an editor left open past the wake time does not snooze again', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final g = store.groups.first;
    final t = g.tasks.removeAt(0)
      ..snoozed = true
      ..wakeAt = DateTime.now().add(const Duration(hours: 1));
    g.snoozed.add(t);
    store.showSnoozed = true;
    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await openEditor(
      tester,
      find.descendant(
        of: find.ancestor(of: find.text(t.title), matching: find.byType(TaskCard)),
        matching: find.byTooltip('Más'),
      ),
    );
    await tester.pumpAndSettle();
    store.tick(now: DateTime.now().add(const Duration(hours: 2))); // wakes while the editor is open
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((g.sectionOf(t), t.wakeAt), (Section.pending, null));
  });

  testWidgets('priority and optional are set in the editor, shown on the card and filterable', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final g = store.groups.first;
    final t = g.tasks.first;
    await openEditor(tester, find.byTooltip('Más').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alta'));
    await tester.tap(find.text('Opcional'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect((t.priority, t.optional), (Priority.high, true));
    expect(find.text('Alta'), findsOneWidget);
    expect(find.text('opcional'), findsOneWidget);

    await tester.tap(find.byTooltip('Filtrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Alta'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskCard), findsOneWidget);
    expect(find.textContaining('1/${g.tasks.length}', findRichText: true), findsOneWidget);

    // A new task the filters hide says so.
    await tester.enterText(find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace'), 'Sin prioridad');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Añadida, pero los filtros la ocultan'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Con enlace'));
    await tester.pumpAndSettle();
    expect(find.text('Nada con estos filtros'), findsOneWidget);

    // Closing the chips clears them.
    await tester.tap(find.byTooltip('Filtrar'));
    await tester.pumpAndSettle();
    expect(find.byType(FilterChip), findsNothing);
    expect(find.text('Sin prioridad'), findsOneWidget);
  });

  testWidgets('title-only cards stay compact; cards with details grow as needed', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final g = store.groups.first;
    g.tasks.insertAll(0, [Task.create(title: 'Corta'), Task.create(title: 'Con día', day: DateTime.now())]);
    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));

    final simple = find.ancestor(of: find.text('Corta'), matching: find.byType(TaskCard));
    final detailed = find.ancestor(of: find.text('Con día'), matching: find.byType(TaskCard));
    final simpleHeight = tester.getSize(simple).height;
    expect(simpleHeight, lessThan(50));
    expect(tester.getSize(detailed).height, greaterThan(simpleHeight));
  });

  testWidgets('the three-dot menu snoozes for the set time or trashes', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.snoozeHours = 3;

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final g = store.groups.first;
    final a = g.tasks[0], b = g.tasks[1];
    // Compact actions and padding keep cards short.
    expect(tester.getSize(find.byType(TaskCard).first).height, lessThan(54));
    await openEditor(tester, find.byTooltip('Más').first);
    expect(find.widgetWithText(TextField, a.title), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    final before = DateTime.now();
    await tester.tap(find.byTooltip('Más').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Posponer'));
    await tester.pumpAndSettle();
    expect(g.sectionOf(a), Section.snoozed);
    expect(a.wakeAt!.difference(before).inMinutes, inInclusiveRange(179, 180));

    await tester.tap(find.byTooltip('Más').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover a la papelera'));
    await tester.pumpAndSettle();
    expect(g.sectionOf(b), Section.trash);
  });

  testWidgets('a subgroup is created from the header button and shown in the sidebar and path', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final parent = store.groups.first;
    await tester.tap(find.byTooltip('Nuevo subgrupo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Hijo');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();
    final child = store.groups.last;
    expect((child.name, child.parent, child.color), ('Hijo', parent.id, parent.color));
    // Indented under its parent in the sidebar.
    final names = find.text('Hijo');
    expect(tester.getTopLeft(names.first).dx, greaterThan(tester.getTopLeft(find.text(parent.name).first).dx));
    expect(find.text('/'), findsNWidgets(2)); // Grupos / parent / Hijo
    await tester.tap(find.text(parent.name).last); // the path links back up
    await tester.pumpAndSettle();
    expect(store.lastView, parent.id);
  });

  testWidgets('the deepest level offers no subgroup, and long names are cut on a phone', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final top = store.groups.first;
    final a = store.addGroup('Vacaciones de verano en la costa', 'blue', parent: top.id);
    final b = store.addGroup('Reservas de hoteles y vuelos', 'blue', parent: a.id);
    store.lastView = b.id;
    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    expect(tester.takeException(), isNull); // nothing overflows
    expect(tester.widget<Text>(find.text(a.name)).overflow, TextOverflow.ellipsis);
    expect(find.byTooltip('Filtrar'), findsOneWidget);
    expect(find.byTooltip('Nuevo subgrupo'), findsNothing);
  });

  testWidgets('progress is edited in the editor and shown on the card', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final task = store.groups.first.tasks.first;
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await openEditor(tester, find.byTooltip('Más').first);
    await tester.pumpAndSettle();
    // Slider spans 0-100 in 5-point steps: dragging it to the middle gives 50.
    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(task.progress, 50);
    expect(find.text('50%'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0.5);
  });

  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await tester.pumpAndSettle();
  }

  testWidgets('the undo notice leaves on its own; a failed save stays until closed', (tester) async {
    await open(tester, const Size(1200, 900));
    await tester.tap(find.byTooltip('Eliminar').first);
    await tester.pumpAndSettle();
    expect(find.text('Deshacer'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text('Deshacer'), findsNothing);

    store.problem.value = StoreProblem.unsaved;
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    expect(find.textContaining('No se pudieron guardar los cambios'), findsOneWidget);
  });

  testWidgets('an unreadable data file is announced when the app opens', (tester) async {
    store.problem.value = StoreProblem.unreadable;
    await open(tester, const Size(400, 900));
    expect(find.textContaining('No se pudieron leer tus datos'), findsOneWidget);
  });

  testWidgets('Ctrl+K still works after clicking outside a field', (tester) async {
    await open(tester, const Size(1200, 900));
    await tester.tap(find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace'));
    await tester.pump();
    await tester.tapAt(const Offset(800, 60), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Buscar')).focusNode!.hasFocus, true);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('a store change does not animate the theme', (tester) async {
    await open(tester, const Size(1200, 900));
    store.changed();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.hasRunningAnimations, false);
  });

  testWidgets('a link that cannot be parsed says so', (tester) async {
    store.groups.first.tasks.insert(0, Task.create(title: 'Mala', url: 'nota: algo'));
    await open(tester, const Size(1200, 900));
    await tester.tap(find.text('Mala'));
    await tester.pump();
    expect(find.text('No se pudo abrir el enlace'), findsOneWidget);
  });

  testWidgets('saving without a title explains what is missing', (tester) async {
    await open(tester, const Size(1200, 1200));
    await tester.tap(find.byTooltip('Ajustes de la nueva tarea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un título o un enlace'), findsOneWidget);
  });

  testWidgets('the list reaches the edge of a wide window; its content does not', (tester) async {
    await open(tester, const Size(1920, 900));
    expect(tester.getRect(find.byType(CustomScrollView).last).right, 1920);
    expect(tester.getRect(find.byType(TaskCard).first).right, 256 + 1048);
  });

  testWidgets('the priority tag never covers the card buttons', (tester) async {
    store.groups.first.tasks.insert(0, Task.create(title: 'P', priority: Priority.high));
    await open(tester, const Size(400, 900));
    final card = find.byType(TaskCard).first;
    final tag = tester.getRect(find.descendant(of: card, matching: find.text('Alta')));
    expect(tag.overlaps(tester.getRect(find.descendant(of: card, matching: find.byTooltip('Más')))), false);
  });

  testWidgets('phone search: Enter shows the results and the header clears them', (tester) async {
    await open(tester, const Size(400, 900));
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Buscar'), 'repositorio');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(TaskCard), findsOneWidget);
    await tester.tap(find.byTooltip('Limpiar búsqueda'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskCard), findsWidgets);
    expect(find.byTooltip('Limpiar búsqueda'), findsNothing);
  });

  testWidgets('settings: fits large text, retitles with the language, asks before emptying trash', (tester) async {
    final g = store.groups.first;
    g.trash.add(Task.create(title: 'Vieja')..deletedAt = DateTime.now().subtract(const Duration(days: 5)));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, const Size(400, 2400));
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Configuración'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    Future<void> pick(String days) async {
      await tester.tap(find.text('30 días'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(days).last);
      await tester.pumpAndSettle();
    }

    await pick('1 día');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect((store.trashDays, g.trash.length), (30, 1));
    await pick('7 días'); // nothing that old: no question
    expect((store.trashDays, g.trash.length), (7, 1));

    store.language = 'en';
    store.changed();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
  });

  testWidgets('closing the window waits for the last change to be saved', (tester) async {
    await open(tester, const Size(1200, 900));
    await tester.runAsync(() async {
      store.addTask(store.groups.first, Task.create(title: 'Última'));
      await tester.binding.handleRequestAppExit();
      expect(store.file.readAsStringSync(), contains('Última'));
    });
  });

  testWidgets('a link to a file or program asks before opening', (tester) async {
    final opened = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') opened.add((call.arguments as Map)['url'] as String);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    store.groups.first.tasks.insertAll(0, [Task.create(title: 'Fotos', url: 'file:///tmp/x.exe'), Task.create(title: 'Web', url: 'https://a.com/x')]);
    await open(tester, const Size(1200, 900));
    await tester.tap(find.text('Fotos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    await tester.tap(find.text('Fotos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Web'));
    await tester.pumpAndSettle();
    expect(opened, ['file:///tmp/x.exe', 'https://a.com/x']);
  });

  testWidgets('a click outside the editor keeps what was typed; Escape cancels', (tester) async {
    await open(tester, const Size(1200, 1200));
    await openEditor(tester, find.byTooltip('Más').first);
    await tester.enterText(find.widgetWithText(TextField, 'Nota (opcional)'), 'Una nota larga');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Una nota larga'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('the day of a very old task can be changed', (tester) async {
    store.groups.first.tasks.first.day = DateTime(2010, 5, 3);
    await open(tester, const Size(1200, 1200));
    await openEditor(tester, find.byTooltip('Más').first);
    await tester.tap(find.text('lunes 3 may 2010').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  group('cards on a wide window', () {
    void wide(WidgetTester tester) {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('an unfolded note and an open menu survive a card added above', (tester) async {
      wide(tester);
      final g = store.groups.first;
      await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
      await tester.tap(find.text('Ver más'));
      await tester.pumpAndSettle();
      final t = g.tasks[1];
      final card = find.ancestor(of: find.text(t.title), matching: find.byType(TaskCard));
      await tester.tap(find.descendant(of: card, matching: find.byTooltip('Más')));
      await tester.pumpAndSettle();

      store.addTask(g, Task.create(title: 'Nueva')); // as when a snoozed task wakes
      await tester.pumpAndSettle();
      expect(find.text('Ver menos'), findsOneWidget);
      await tester.tap(find.text('Mover a la papelera'));
      await tester.pumpAndSettle();
      expect(g.sectionOf(t), Section.trash);
    });

    testWidgets('a completed card that is fading out takes no more clicks', (tester) async {
      wide(tester);
      final g = store.groups.first;
      await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
      final t = g.tasks[1];
      final card = find.ancestor(of: find.text(t.title), matching: find.byType(TaskCard));
      await tester.tap(find.descendant(of: card, matching: find.byTooltip('Completar')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.descendant(of: card, matching: find.byTooltip('Eliminar')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(g.sectionOf(t), Section.done); // not trashed and then back to pending
    });

    testWidgets('another group opens at its top', (tester) async {
      wide(tester);
      final a = store.addGroup('Uno', 'blue'), b = store.addGroup('Dos', 'blue');
      store.addTasks(a, [for (var i = 0; i < 50; i++) Task.create(title: 'a$i')]);
      store.addTasks(b, [for (var i = 0; i < 50; i++) Task.create(title: 'b$i')]);
      store.lastView = a.id;
      await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
      await tester.drag(find.text('a3'), const Offset(0, -1500));
      await tester.pumpAndSettle();
      expect(find.text('a0'), findsNothing);
      await tester.tap(find.text('Dos'));
      await tester.pumpAndSettle();
      expect(find.text('b0'), findsOneWidget);
    });
  });
}
