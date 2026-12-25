import 'dart:typed_data';

import 'package:empucad/app.dart';
import 'package:empucad/domain/entities/scene_node.dart';
import 'package:empucad/presentation/state/editor_notifier.dart';
import 'package:empucad/presentation/state/engine_providers.dart';
import 'package:empucad/presentation/state/export_service.dart';
import 'package:empucad/presentation/viewport/canvas_scene_renderer.dart';
import 'package:empucad/presentation/viewport/viewport.dart';
import 'package:empucad/presentation/widgets/outliner_panel.dart';
import 'package:flutter/material.dart' hide Viewport;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_geometry_engine.dart';
import 'support/fake_text_shaper.dart';

/// No real file dialogs in tests.
class _NoFiles implements ExportService, ImportService {
  @override
  Future<bool> save({required String suggestedName, required String extension, required Uint8List bytes}) async => false;
  @override
  Future<String?> pickText({required List<String> extensions}) async => null;
  @override
  Future<Uint8List?> pickBytes({required List<String> extensions}) async => null;
}

void main() {
  testWidgets('adds a box from the palette, the engine builds it, and undo removes it', (tester) async {
    tester.view.physicalSize = const Size(1400, 900); // wide layout: sidebar visible
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final engine = FakeGeometryEngine();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          engineProvider.overrideWithValue(engine),
          exportServiceProvider.overrideWithValue(_NoFiles()),
          importServiceProvider.overrideWithValue(_NoFiles()),
          // flutter_scene needs a GPU; the software renderer runs in tests
          sceneRendererProvider.overrideWithValue(const CanvasSceneRenderer()),
        ],
        child: const EmpuCadApp(),
      ),
    );

    expect(find.text('EmpuCAD'), findsOneWidget);
    expect(find.text('Select a shape to edit it.'), findsOneWidget);

    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();
    expect(engine.primitiveCalls, 1, reason: 'the evaluator asked the engine for one box');
    expect(find.text('Select a shape to edit it.'), findsNothing, reason: 'the new box is selected');

    await tester.tap(find.byTooltip('Undo (Ctrl+Z)'));
    await tester.pumpAndSettle();
    expect(find.text('Select a shape to edit it.'), findsOneWidget, reason: 'undo removed the box and its selection');
  });

  testWidgets('the workspace switch shows the CNC and laser panels', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          engineProvider.overrideWithValue(FakeGeometryEngine()),
          exportServiceProvider.overrideWithValue(_NoFiles()),
          importServiceProvider.overrideWithValue(_NoFiles()),
          sceneRendererProvider.overrideWithValue(const CanvasSceneRenderer()),
        ],
        child: const EmpuCadApp(),
      ),
    );

    await tester.tap(find.text('Laser'));
    await tester.pumpAndSettle();
    expect(find.text('LASER BED'), findsOneWidget);
    expect(find.text('LAYERS'), findsOneWidget);
    expect(find.textContaining('Generate laser job'), findsOneWidget);
  });

  testWidgets('a narrow window moves rarely used actions into menus and keeps the workspace switch reachable', (tester) async {
    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          engineProvider.overrideWithValue(FakeGeometryEngine()),
          exportServiceProvider.overrideWithValue(_NoFiles()),
          importServiceProvider.overrideWithValue(_NoFiles()),
          sceneRendererProvider.overrideWithValue(const CanvasSceneRenderer()),
        ],
        child: const EmpuCadApp(),
      ),
    );

    expect(find.text('File'), findsOneWidget);
    expect(find.byTooltip('More actions'), findsOneWidget);
    expect(find.byTooltip('Duplicate (Ctrl+D)'), findsNothing, reason: 'moved into the More menu');
    expect(find.text('Design'), findsOneWidget, reason: 'workspace switch is still there');
    expect(tester.takeException(), isNull, reason: 'no overflow on a phone-width window');
  });

  testWidgets('the File menu lists labelled actions, and the theme can be switched', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          engineProvider.overrideWithValue(FakeGeometryEngine()),
          exportServiceProvider.overrideWithValue(_NoFiles()),
          importServiceProvider.overrideWithValue(_NoFiles()),
          sceneRendererProvider.overrideWithValue(const CanvasSceneRenderer()),
        ],
        child: const EmpuCadApp(),
      ),
    );

    await tester.tap(find.text('File'));
    await tester.pumpAndSettle();
    for (final label in ['Open…', 'Save…', 'Import SVG…', 'Import STL…', 'Export STL…']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tapAt(const Offset(5, 5)); // dismiss the menu
    await tester.pumpAndSettle();

    expect(Theme.of(tester.element(find.byType(Scaffold).first)).brightness, Brightness.dark);
    await tester.tap(find.byTooltip('Switch to the light theme'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(Scaffold).first)).brightness, Brightness.light);
  });

  Future<ProviderContainer> pumpApp(WidgetTester tester, {Size size = const Size(1400, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          engineProvider.overrideWithValue(FakeGeometryEngine()),
          textShaperProvider.overrideWithValue(FakeTextShaper()),
          exportServiceProvider.overrideWithValue(_NoFiles()),
          importServiceProvider.overrideWithValue(_NoFiles()),
          sceneRendererProvider.overrideWithValue(const CanvasSceneRenderer()),
        ],
        child: const EmpuCadApp(),
      ),
    );
    return ProviderScope.containerOf(tester.element(find.byType(EmpuCadApp)));
  }

  Finder inOutliner(String text) => find.descendant(of: find.byType(OutlinerPanel), matching: find.text(text));

  testWidgets('the object list shows what you add; hide and lock toggle and the status bar says so', (tester) async {
    await pumpApp(tester);
    expect(find.textContaining('Nothing here yet'), findsOneWidget);
    expect(find.text('Nothing selected'), findsOneWidget);

    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();
    expect(inOutliner('Box n1'), findsOneWidget);
    expect(find.text('Box  20 x 20 x 20 mm'), findsOneWidget, reason: 'the status bar reports the selection\'s size');

    await tester.tap(find.byTooltip('Hide Box n1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Show Box n1'), findsOneWidget);

    await tester.tap(find.byTooltip('Lock Box n1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unlock Box n1'), findsOneWidget);
    expect(find.text('hidden, locked'), findsOneWidget, reason: 'the status bar explains why it behaves differently');
  });

  testWidgets('double-tapping an object renames it', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();

    final row = inOutliner('Box n1');
    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Base plate');
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();

    expect(inOutliner('Base plate'), findsOneWidget);
    expect(container.read(documentProvider).find('n1')!.name, 'Base plate');
  });

  testWidgets('arrow keys nudge the selection by the grid step, Shift by ten times it, and the step is selectable', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();
    double x() => container.read(documentProvider).find('n1')!.placement.x;
    expect(x(), 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(x(), 1, reason: 'default grid step is 1 mm');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(x(), 11, reason: 'Shift moves ten steps');

    await tester.tap(find.text('1 mm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 mm'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(x(), 5, reason: '11 - 5 = 6, snapped to the 5 mm grid');
  });

  testWidgets('a locked object ignores the arrow keys', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Lock Box n1'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(container.read(documentProvider).find('n1')!.placement.x, 0);
  });

  testWidgets('on a narrow window the side panel button is in the toolbar and there is no floating button over the status bar', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(480, 900));
    expect(find.byTooltip('Open the side panel'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Nothing selected'), findsOneWidget, reason: 'the status bar is visible');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mirror copy to the right adds a second object next to the first and selects both', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();
    expect(container.read(documentProvider).roots, hasLength(1));

    await tester.tap(find.byTooltip('Mirror or flip the selection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mirror copy to the right'));
    await tester.pumpAndSettle();

    final roots = container.read(documentProvider).roots;
    expect(roots, hasLength(2));
    expect(
      roots[1].placement.x,
      closeTo(roots[0].placement.x + 20, 1e-9),
      reason: 'a 20 mm box mirrored about its right edge moves 20 mm over',
    );
    expect(find.text('2 selected  40 x 20 x 20 mm'), findsOneWidget);
  });

  testWidgets('Flip left to right keeps one object and can be undone', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mirror or flip the selection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flip left ↔ right'));
    await tester.pumpAndSettle();
    expect(container.read(documentProvider).roots, hasLength(1));
    expect(container.read(editorProvider).canUndo, isTrue);
  });

  testWidgets('Add text validates as you type, puts the text in the object list, and Edit text redraws it', (tester) async {
    final container = await pumpApp(tester);
    FilledButton confirm(String label) => tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(confirm('Add text').onPressed, isNull, reason: 'nothing typed yet');

    await tester.enterText(find.byType(TextField).first, 'Hello');
    await tester.pump();
    expect(confirm('Add text').onPressed, isNotNull);

    await tester.enterText(find.widgetWithText(TextField, 'Height'), '');
    await tester.pump();
    expect(find.text('Check the numbers.'), findsOneWidget);
    expect(confirm('Add text').onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Height'), '12');
    await tester.pump();

    await tester.tap(find.widgetWithText(FilledButton, 'Add text'));
    await tester.pumpAndSettle();
    expect(inOutliner('Hello'), findsOneWidget);
    final made = container.read(documentProvider).roots.single as OutlineNode;
    expect([made.text!.text, made.text!.sizeMm, made.height], ['Hello', 12, 2]);

    await tester.tap(find.text('Edit text…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Bye');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await tester.pumpAndSettle();
    expect(inOutliner('Bye'), findsOneWidget, reason: 'the automatic name follows the text');
    expect((container.read(documentProvider).roots.single as OutlineNode).text!.text, 'Bye');
  });

  testWidgets('cancelling the text dialog adds nothing', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Nope');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(container.read(documentProvider).roots, isEmpty);
  });
}
