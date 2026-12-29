import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/network/art.dart';
import 'package:learner_ui/composition/network/desk.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/composition/network/take.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('a tutor demonstration, shortcut and undo stay in their own takes', () {
    final a = NetworkTake();
    expect(a.route, isEmpty);
    expect(a.demonstrate(), isTrue);
    expect(a.session.history.single.author, Author.tutor);
    expect(a.route, ['Laptop', 'Server', 'Database']);
    final b = a.fork();
    expect(b.canUndo, isFalse);
    b.connect(b.to, b.from);
    expect(b.hops, 2);
    expect(b.demonstrate(), isTrue);
    expect(b.cables, hasLength(3));
    expect(closingLine([a, b]), 'The round trip went from 4 hops to 2.');
    b.toggle(b.cables.last);
    expect(b.hops, 4);
    b.power('Server');
    expect(b.route, isEmpty);
    expect(b.demonstrate(), isFalse);
    b.undo();
    b.undo();
    expect(b.hops, 2);
    a.undo();
    expect(a.cables, isEmpty);
    expect(b.hops, 2);
    b.endpoints('Database', 'Server');
    expect(closingLine([a, b]), 'Your network in 2 drawings');
  });
  test('turning a sketch into a relay and removing it are reversible', () {
    final take = NetworkTake();
    final stroke = take.draw([Offset.zero, const Offset(30, 40)]);
    take.add(Piece.server, Offset.zero, replace: stroke);
    take.connect('Server 2', take.from);
    take.connect('Server 2', take.to);
    take.remove('Server 2');
    expect(take.cables, isEmpty);
    take.undo();
    expect(take.hops, 4);
    take.undo();
    take.undo();
    take.undo();
    expect(take.ink.keys, [stroke]);
    expect(take.session.problems, isEmpty);
  });
  test('a fork never overwrites the original strokes or notes', () {
    final a = NetworkTake();
    a.draw([Offset.zero, const Offset(22, 33)]);
    a.note(Offset.zero, 'First');
    final b = a.fork();
    b.draw([Offset.zero, const Offset(34, 12)]);
    b.note(Offset.zero, 'Second');
    expect(b.ink, hasLength(2));
    expect(b.notes.map((n) => n.text), ['First', 'Second']);
    expect(a.notes.single.text, 'First');
  });

  for (final size in [
    const Size(1240, 780),
    const Size(375, 720),
    const Size(760, 350),
    const Size(320, 568),
  ]) {
    testWidgets('compare and reopen both routes at $size', (t) async {
      await showDesk(t, size: size, text: size.width == 320 ? 1.8 : 1);
      await press(t, 'Send');
      expect(find.textContaining('No route'), findsOneWidget);
      await press(t, 'Show me');
      expect(find.textContaining('4 hops'), findsOneWidget);
      if (find.text('Actions').evaluate().isNotEmpty) {
        await t.tap(find.text('Actions'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 450));
      }
      await t.tap(find.text('Duplicate'));
      await t.pumpAndSettle();
      final start = t.getCenter(find.byKey(const Key('socket Laptop 1')));
      final end = t.getCenter(find.byKey(const Key('socket Database -1')));
      await t.dragFrom(start, end - start);
      await t.pump();
      await press(t, 'Send');
      expect(find.textContaining('2 hops'), findsOneWidget);
      await press(t, 'Wrap up');
      expect(
        find.text('The round trip went from 4 hops to 2.'),
        findsOneWidget,
      );
      expect(find.text('Show me'), findsNothing);
      final original = find.byKey(const Key('open take 0'));
      await t.ensureVisible(original);
      await t.pumpAndSettle();
      await t.tap(original);
      await t.pumpAndSettle();
      expect(desk(t).hops, 4);
      await press(t, 'Wrap up');
      final second = find.byKey(const Key('open take 1'));
      await t.ensureVisible(second);
      await t.pumpAndSettle();
      await t.tap(second);
      await t.pumpAndSettle();
      expect(desk(t).hops, 2);
      await t.tap(find.byTooltip('Undo'));
      await t.pump();
      expect(desk(t).hops, 4);
    });
  }

  testWidgets('a failed cable and a detour each keep the earlier drawing', (
    t,
  ) async {
    await showDesk(t);
    await press(t, 'Show me');
    final original = desk(t);
    await press(t, 'Test a broken cable');
    final broken = desk(t);
    expect(original.hops, 4);
    expect(broken.route, isEmpty);
    expect(broken.cables.where((c) => !c.enabled), hasLength(1));
    await press(t, 'Show me');
    expect(desk(t).hops, 4);
    expect(desk(t).resilient, isFalse);
    expect(broken.route, isEmpty);
    expect(original.hops, 4);
    await press(t, 'Wrap up');
    for (final name in ['First route', 'Cable failure', 'Alternate route']) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('machine actions can disconnect without powering off', (t) async {
    await showDesk(t);
    await press(t, 'Show me');
    final laptop = find.byKey(const Key('device Laptop'));
    await t.tap(laptop);
    await t.pump();
    await t.tap(laptop);
    await t.pumpAndSettle();
    await press(t, 'Disconnect Server');
    expect(desk(t).devices['Laptop']!.online, isTrue);
    expect(desk(t).cables, hasLength(1));
    await t.tap(find.byTooltip('Undo'));
    await t.pump();
    expect(desk(t).hops, 4);
  });

  testWidgets('Show me preserves a learner shortcut and notes', (t) async {
    await showDesk(t);
    final original = desk(t);
    original.connect(original.from, original.to);
    original.note(Offset.zero, 'Keep me');
    await press(t, 'Show me');
    expect(original.cables, hasLength(1));
    expect(desk(t).cables, hasLength(3));
    expect(desk(t).notes.single.text, 'Keep me');
    expect(desk(t).hops, 2);
  });

  testWidgets(
    'removing a copy requires confirmation and leaves the original intact',
    (t) async {
      await showDesk(t);
      await press(t, 'Show me');
      final original = desk(t);
      await press(t, 'Duplicate');
      await t.tap(find.byTooltip('Remove drawing'));
      await t.pumpAndSettle();
      await press(t, 'Keep');
      expect(desk(t), isNot(original));
      await t.tap(find.byTooltip('Remove drawing'));
      await t.pumpAndSettle();
      await press(t, 'Remove');
      expect(desk(t), same(original));
      expect(desk(t).hops, 4);
      expect(find.text('My copy'), findsNothing);
    },
  );
  testWidgets(
    'long notes keep every line on the paper and in the touch target',
    (t) async {
      await showDesk(t);
      await t.tap(find.byKey(const Key('add Note')));
      await t.pumpAndSettle();
      const text = 'One\nTwo\nThree\nFour\nFive\nSix';
      await t.enterText(find.byKey(const Key('note text')), text);
      await press(t, 'Done');
      final note = desk(t).notes.single;
      expect(noteBounds(note, 1).height, greaterThan(112));
      expect(
        noteBounds(note, 1.5).height,
        greaterThan(noteBounds(note, 1).height),
      );
      final paper = find.byKey(Key('note ${note.id}'));
      await t.tapAt(t.getRect(paper).bottomCenter - const Offset(0, 6));
      await t.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
    },
  );

  testWidgets('a cable interrupted during a reply cannot report success', (
    t,
  ) async {
    await showDesk(t, still: false);
    await t.tap(find.text('Show me'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1950));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Reply · Database → Server'), findsOneWidget);
    final take = desk(t);
    final center = t.getCenter(find.byKey(const Key('device Server')));
    final left = t.getCenter(find.byKey(const Key('device Laptop')));
    final scale = (center.dx - left.dx) / 230;
    final cable = NetworkView(take).wires.values.first;
    final mid = center + (cable[18] - take.devices['Server']!.at) * scale;
    await t.tapAt(mid);
    await t.pump();
    await t.tap(find.text('Disable'));
    await t.pump();
    await t.pump(const Duration(seconds: 5));
    expect(take.route, isEmpty);
    expect(find.textContaining('Reply received'), findsNothing);
    expect(find.textContaining('cable off'), findsOneWidget);
  });

  testWidgets(
    'a second finger cancels ink, Fit recovers, loops convert and undo',
    (t) async {
      await showDesk(t);
      final center =
          t.getCenter(find.byKey(const Key('device Laptop'))) +
          const Offset(0, -155);
      final one = await t.startGesture(center);
      await one.moveBy(const Offset(20, 10));
      final two = await t.startGesture(center + const Offset(50, 0));
      await two.moveBy(const Offset(80, 0));
      await one.up();
      await two.up();
      await t.pump();
      expect(desk(t).ink, isEmpty);
      await t.tap(find.byTooltip('Show whole drawing'));
      await t.pumpAndSettle();
      final circle = await t.startGesture(center + const Offset(50, 0));
      for (var i = 1; i <= 30; i++) {
        await circle.moveTo(
          center + Offset.fromDirection(math.pi * i / 15, 50),
        );
      }
      await circle.up();
      await t.pumpAndSettle();
      await t.tap(find.text('Server').last);
      await t.pumpAndSettle();
      expect(desk(t).devices, contains('Server 2'));
      expect(desk(t).ink, isEmpty);
      await t.tap(find.byTooltip('Undo'));
      await t.pump();
      expect(desk(t).ink, hasLength(1));
    },
  );

  testWidgets('the sender stays put between takes and each has a camera', (
    t,
  ) async {
    await showDesk(t, still: false);
    final start = t.getCenter(find.text('Send'));
    final first = t.getCenter(find.byKey(const Key('device Laptop')));
    await t.tap(find.text('Duplicate'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Send'), findsOneWidget);
    expect(t.getCenter(find.text('Send')), start);
    await t.pump(const Duration(milliseconds: 450));
    await t.tap(find.byTooltip('Zoom in'));
    await t.pump();
    expect(t.getCenter(find.byKey(const Key('device Laptop'))), isNot(first));
    await t.tap(find.text('First route'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    await t.pump();
    expect(t.getCenter(find.byKey(const Key('device Laptop'))), first);
  });

  testWidgets('tap to connect, scratch to remove, undo, move and add', (
    t,
  ) async {
    await showDesk(t);
    final laptop = find.byKey(const Key('device Laptop'));
    await t.tap(laptop);
    await t.pump();
    await t.tap(find.byKey(const Key('device Database')));
    await t.pump();
    expect(desk(t).hops, 2);
    final mid = t.getCenter(find.byKey(const Key('device Server')));
    final pt = Offset(mid.dx, t.getCenter(laptop).dy + 34);
    final scratch = await t.startGesture(pt - const Offset(0, 60));
    for (final dy in [60.0, -60.0, 60.0, -60.0]) {
      await scratch.moveTo(pt + Offset(0, dy));
    }
    await scratch.up();
    await t.pump();
    expect(desk(t).cables, isEmpty);
    await t.tap(find.byTooltip('Undo'));
    await t.pump();
    expect(desk(t).hops, 2);
    final before = t.getCenter(laptop);
    await t.drag(laptop, const Offset(40, -45));
    await t.pump();
    expect(
      (t.getCenter(laptop) - before - const Offset(40, -45)).distance,
      lessThan(.001),
    );
    final shelf = find.byKey(const Key('add Database'));
    await t.dragFrom(
      t.getCenter(shelf),
      mid + const Offset(170, 0) - t.getCenter(shelf),
    );
    await t.pumpAndSettle();
    expect(desk(t).devices, contains('Database 2'));
    await t.tap(find.byKey(const Key('add Note')));
    await t.pumpAndSettle();
    await t.enterText(
      find.byKey(const Key('note text')),
      'Try a different relay',
    );
    await press(t, 'Done');
    expect(desk(t).notes.single.text, 'Try a different relay');
  });
}

NetworkTake desk(WidgetTester t) =>
    t.widget<DeskSurface>(find.byType(DeskSurface)).take;
Future<void> showDesk(
  WidgetTester t, {
  Size size = const Size(1000, 760),
  bool still = true,
  double text = 1,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: const Study(true).theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: still,
          textScaler: TextScaler.linear(text),
        ),
        child: child!,
      ),
      home: const NetworkDesk(),
    ),
  );
}

Future<void> press(WidgetTester t, String label) async {
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}
