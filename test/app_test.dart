import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quicktasktic/main.dart';
import 'package:quicktasktic/store.dart';

void main() {
  late Directory dir;
  late AppStore store;

  // Real async zone: file IO here would deadlock inside testWidgets' fake zone.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('qtt');
    store = AppStore(File('${dir.path}/data.json'))..language = 'es';
    await store.load();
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
    await tester.testTextInput.receiveAction(TextInputAction.done);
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
    await tester.testTextInput.receiveAction(TextInputAction.done);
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
}
