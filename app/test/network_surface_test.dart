import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/network/art.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/composition/network/take.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final field = find.byKey(const Key('note text'));

  testWidgets('a new note is typed on the mat and Done keeps it once', (
    t,
  ) async {
    final desk = await show(t);
    desk.editor.start(const Offset(0, 80));
    await t.pumpAndSettle();
    expect(desk.editor.focus.hasFocus, isTrue);
    await t.enterText(field, '  Try a relay ');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(field, findsNothing);
    expect(desk.take.notes.single.text, 'Try a relay');
    expect(desk.take.session.history, hasLength(1));
    desk.undo();
    expect(desk.take.notes, isEmpty);
  });

  testWidgets('an outside press keeps the note and still does its own work', (
    t,
  ) async {
    final desk = await show(t);
    desk.editor.start(const Offset(0, 80));
    await t.pumpAndSettle();
    await t.enterText(field, 'First');
    await t.tap(find.text('App control'));
    await t.pumpAndSettle();
    expect(desk.pressed, 1);
    expect(desk.take.notes.single.text, 'First');

    desk.editor.start(const Offset(180, -110));
    await t.pumpAndSettle();
    await t.enterText(field, 'Second');
    await t.dragFrom(at(t, const Offset(-230, 62)), const Offset(-30, -40));
    await t.pumpAndSettle();
    expect(desk.take.notes, hasLength(2));
    expect(
      desk.take.devices['Laptop']!.at,
      isNot(const Offset(-230, 62)),
      reason: 'the press that kept the note also drags the laptop',
    );
  });

  testWidgets('losing focus keeps the note, tabbing to its buttons does not', (
    t,
  ) async {
    final desk = await show(t);
    desk.editor.start(const Offset(0, 80));
    await t.pumpAndSettle();
    await t.enterText(field, 'Blurred');
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    expect(desk.editor.focus.hasFocus, isFalse);
    expect(desk.editor.editing, isTrue);
    FocusManager.instance.primaryFocus!.unfocus();
    await t.pumpAndSettle();
    expect(desk.editor.editing, isFalse);
    expect(desk.take.notes.single.text, 'Blurred');
  });

  testWidgets('an existing note opens in place, cancels, deletes and undoes', (
    t,
  ) async {
    final desk = await show(t);
    desk.take.note(const Offset(0, 80), 'Original');
    desk.redraw();
    await t.pump();

    await t.tapAt(at(t, const Offset(0, 80)));
    await t.pumpAndSettle();
    expect(find.text('Original'), findsOneWidget);
    await t.enterText(field, 'Changed');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(desk.take.notes.single.text, 'Original');
    expect(desk.escapes, 0);

    await t.tapAt(at(t, const Offset(0, 80)));
    await t.pumpAndSettle();
    desk.editor.finish();
    expect(desk.take.session.history, hasLength(1), reason: 'nothing changed');

    await t.pumpAndSettle();
    await t.tapAt(at(t, const Offset(0, 80)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Delete note'));
    await t.pumpAndSettle();
    expect(desk.take.notes, isEmpty);
    desk.undo();
    expect(desk.take.notes.single.text, 'Original');
  });

  testWidgets('moving a note while writing is one undo; at rest it drags', (
    t,
  ) async {
    final desk = await show(t);
    desk.take.note(const Offset(0, 80), 'Here');
    desk.redraw();
    await t.pump();
    await t.dragFrom(at(t, const Offset(0, 80)), const Offset(30, 10));
    await t.pumpAndSettle();
    final rested = desk.take.notes.single.at;
    expect(rested, isNot(const Offset(0, 80)));
    expect(field, findsNothing);

    await t.tapAt(at(t, rested));
    await t.pumpAndSettle();
    await t.enterText(field, 'There');
    await t.drag(find.byKey(const Key('note grip')), const Offset(-60, -50));
    await t.pumpAndSettle();
    expect(desk.editor.finish(), isTrue);
    await t.pumpAndSettle();
    expect(desk.take.notes.single.text, 'There');
    expect(desk.take.notes.single.at, isNot(rested));
    desk.undo();
    expect(desk.take.notes.single.text, 'Here');
    expect(desk.take.notes.single.at, rested);
  });

  testWidgets('desk shortcuts leave typing alone', (t) async {
    final desk = await show(t);
    await t.sendKeyEvent(LogicalKeyboardKey.digit0);
    expect(desk.fits, 1);
    desk.editor.start(const Offset(0, 80));
    await t.pumpAndSettle();
    await t.enterText(field, 'ab');
    await t.sendKeyEvent(LogicalKeyboardKey.digit0);
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shift);
    expect(desk.fits, 1);
    expect(desk.editor.text.text, 'a\n');
    await t.enterText(field, 'done');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(desk.take.notes.single.text, 'done');
    await t.sendKeyEvent(LogicalKeyboardKey.digit0);
    expect(desk.fits, 2, reason: 'focus returns to the desk');
  });

  testWidgets('a full desk keeps the writing open', (t) async {
    final desk = await show(t);
    for (var i = desk.take.session.parts.length; i < 1000; i++) {
      desk.take.draw(const [Offset(-300, -140), Offset(-299, -140)]);
    }
    desk.editor.start(const Offset(0, 80));
    await t.pumpAndSettle();
    await t.enterText(field, 'No room');
    expect(desk.editor.finish(), isFalse);
    await t.pumpAndSettle();
    expect(find.text('No room'), findsOneWidget);
  });

  testWidgets('a cable offers disable, enable and an undoable disconnect', (
    t,
  ) async {
    final desk = await show(t);
    desk.take.connect('Laptop', 'Database');
    desk.redraw();
    await t.pump();
    final wire = NetworkView(desk.take).wires.values.single;
    final spot = at(t, wire[18]);

    await t.tapAt(spot);
    await t.pumpAndSettle();
    expect(desk.take.hops, 2, reason: 'opening the actions changes nothing');
    await t.tapAt(spot);
    await t.pumpAndSettle();
    expect(find.text('Disconnect'), findsNothing);

    await t.tapAt(spot);
    await t.pumpAndSettle();
    await t.tap(find.text('Disable'));
    await t.pumpAndSettle();
    expect(desk.take.cables.single.enabled, isFalse);
    await t.tapAt(spot);
    await t.pumpAndSettle();
    await t.tap(find.text('Enable'));
    await t.pumpAndSettle();
    expect(desk.take.hops, 2);

    await t.tapAt(spot);
    await t.pumpAndSettle();
    await t.tap(find.text('Disconnect'));
    await t.pumpAndSettle();
    expect(desk.take.cables, isEmpty);
    desk.undo();
    expect(desk.take.hops, 2);
  });

  testWidgets('scratching a cable still removes it without opening actions', (
    t,
  ) async {
    final desk = await show(t);
    desk.take.connect('Laptop', 'Database');
    desk.redraw();
    await t.pump();
    final spot = at(t, NetworkView(desk.take).wires.values.single[18]);
    final pen = await t.startGesture(spot - const Offset(0, 50));
    for (final dy in [50.0, -50.0, 50.0, -50.0]) {
      await pen.moveTo(spot + Offset(0, dy));
    }
    await pen.up();
    await t.pumpAndSettle();
    expect(desk.take.cables, isEmpty);
    expect(find.text('Disconnect'), findsNothing);
  });

  testWidgets('cables and notes work from the keyboard and screen reader', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    final desk = await show(t);
    desk.take
      ..connect('Laptop', 'Database')
      ..note(const Offset(0, 80), 'Read me');
    desk.redraw();
    await t.pump();
    expect(
      find.bySemanticsLabel('Cable from Laptop to Database, on'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Note: Read me'), findsOneWidget);
    Focus.of(
      t.element(
        find.descendant(
          of: find.byKey(const Key('cable Database~Laptop')),
          matching: find.byType(ColoredBox),
        ),
      ),
    ).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Disconnect'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Disconnect'), findsNothing);
    expect(desk.escapes, 0);
    semantics.dispose();
  });

  for (final (size, text) in [
    (const Size(320, 230), 1.8),
    (const Size(375, 340), 1.0),
    (const Size(660, 172), 1.0),
  ]) {
    testWidgets('editing and cable actions fit in $size at text $text', (
      t,
    ) async {
      final desk = await show(t, size: size, text: text);
      desk.editor.start(const Offset(300, 150));
      await t.pumpAndSettle();
      await t.enterText(field, 'A long thought about relays. ' * 5);
      await t.pumpAndSettle();
      final area = Offset.zero & size;
      final paper = t.getRect(find.byKey(const Key('note grip')));
      final done = t.getRect(find.text('Done'));
      expect(area.contains(paper.topLeft), isTrue);
      expect(area.contains(done.bottomRight), isTrue);
      desk.editor.cancel();
      desk.take.connect('Laptop', 'Server');
      desk.redraw();
      await t.pumpAndSettle();
      await t.tapAt(at(t, NetworkView(desk.take).wires.values.single[18]));
      await t.pumpAndSettle();
      for (final label in ['Disable', 'Disconnect']) {
        final box = t.getRect(find.text(label));
        expect(area.contains(box.topLeft), isTrue);
        expect(area.contains(box.bottomRight), isTrue);
      }
    });
  }

  testWidgets('the note stays above the phone keyboard', (t) async {
    final desk = await show(t, size: const Size(375, 600));
    desk.editor.start(const Offset(0, 250));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    final bottom = t.view.physicalSize.height - 300;
    expect(t.getRect(find.text('Done')).bottom, lessThan(bottom));
  });
}

Offset at(WidgetTester t, Offset p) {
  final surface = t.widget<DeskSurface>(find.byType(DeskSurface));
  final origin = surface.area.center + surface.camera.pan;
  return t.getTopLeft(find.byType(DeskSurface)) +
      origin +
      p * surface.camera.scaleIn(surface.area);
}

Future<DeskState> show(
  WidgetTester t, {
  Size size = const Size(900, 560),
  double text = 1,
}) async {
  t.view
    ..physicalSize = size + const Offset(0, 60)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: const Study(true).theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(text),
        ),
        child: child!,
      ),
      home: Desk(size),
    ),
  );
  await t.pumpAndSettle();
  return t.state<DeskState>(find.byType(Desk));
}

/// The part of the network desk that owns the editor and the shortcuts.
class Desk extends StatefulWidget {
  const Desk(this.size, {super.key});
  final Size size;
  @override
  State<Desk> createState() => DeskState();
}

class DeskState extends State<Desk> with SingleTickerProviderStateMixin {
  final take = NetworkTake();
  final camera = DeskCamera();
  final editor = DeskEditor();
  late final travel = AnimationController(vsync: this);
  int pressed = 0, fits = 0, escapes = 0;

  void redraw() => setState(() {});
  void undo() => edit(take.undo, null);
  void edit(VoidCallback action, String? words) => setState(() {
    camera.generation++;
    try {
      action();
    } on Problem catch (_) {}
  });

  @override
  void dispose() {
    editor.dispose();
    travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit0): () => fits++,
        const SingleActivator(LogicalKeyboardKey.escape): () => escapes++,
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            Expanded(
              child: DeskSurface(
                take: take,
                camera: camera,
                area: Offset.zero & widget.size,
                panMode: false,
                selected: null,
                path: const [],
                travel: travel,
                edit: edit,
                choose: (_) {},
                menu: (_) {},
                editor: editor,
                loop: (_, _) {},
                add: (_, _) {},
                feedback: (_) {},
              ),
            ),
            SizedBox(
              height: 60,
              child: TextButton(
                onPressed: () => pressed++,
                child: const Text('App control'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
