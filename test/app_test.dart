import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quicktasktic/main.dart';
import 'package:quicktasktic/models.dart' show dateOnly;
import 'package:quicktasktic/store.dart';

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
    final card = find.ancestor(of: find.text('Ver trailer'), matching: find.byType(Row)).first;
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
    final doneCard = find.ancestor(of: find.text('Ver trailer'), matching: find.byType(Row)).first;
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

  testWidgets('bar link and date buttons attach to the new task; place shows on the card', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    await tester.tap(find.byTooltip('Añadir enlace'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Enlace, email o teléfono'), 'example.com/menu');
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'example.com/menu'), findsOneWidget);

    await tester.tap(find.byTooltip('Asignar a un día'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACEPTAR'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Hoy'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Añadir tarea o pegar un enlace'), 'Cena');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final t = store.groups.first.tasks.first;
    expect((t.title, t.url, t.day), ('Cena', 'https://example.com/menu', dateOnly(DateTime.now())));
    expect(find.byType(InputChip), findsNothing); // attachments are one-shot

    t.place = 'Calle Mayor 3';
    store.changed();
    await tester.pump();
    expect(find.text('Calle Mayor 3'), findsOneWidget);
  });

  testWidgets('progress is edited in the editor and shown on the card', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(QuicktaskticApp(store: store, version: '1.0.0'));
    final task = store.groups.first.tasks.first;
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.tap(find.byTooltip('Editar').first);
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
}
