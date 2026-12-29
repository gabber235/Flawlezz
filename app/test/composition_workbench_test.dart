import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/bench/circuit.dart';
import 'package:learner_ui/composition/bench/tutor.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/workbench.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

const desktop = Size(1280, 900), phone = Size(390, 844);
const hearing = 'Hear the current';
const looking = 'Give me a hint';
const preparation = Duration(milliseconds: 2700);

/// A workbench together with everything its host receives.
class Host {
  Host(this.t);
  final WidgetTester t;
  final tones = <double?>[];
  final saves = <String>[];

  Future<void> open({
    Size size = desktop,
    bool dark = false,
    bool still = true,
    double text = 1,
    String? scene,
    bool readOnly = false,
    bool audible = true,
    Key? key,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: Study(dark).theme,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: still,
              textScaler: TextScaler.linear(text),
            ),
            child: CircuitWorkbench(
              key: key ?? UniqueKey(),
              readOnly: readOnly,
              onTone: audible ? tones.add : null,
              onSave: saves.add,
              initialScene: scene,
            ),
          ),
        ),
      ),
    );
    await t.pump();
  }

  SceneSession get saved => restoreBench(saves.last)!;
  Finder plug(String wire, String side) =>
      find.byKey(ValueKey((wire: wire, side: side)));
  Finder get dial => find.byKey(const ValueKey('dial'));

  /// Starts turning the dial and leaves the pointer down.
  Future<TestGesture> hold({double by = 30}) async {
    final center = t.getCenter(dial);
    final gesture = await t.startGesture(center + const Offset(-35, 0));
    await gesture.moveTo(center + Offset(-30, -by));
    await t.pump();
    return gesture;
  }

  Future<void> turn() async {
    await (await hold()).up();
    await t.pump();
  }

  /// Drags the battery's plus wire onto its minus terminal.
  Future<void> shortCircuit() async {
    await t.dragFrom(
      t.getCenter(plug('wire1', 'to')),
      t.getCenter(plug('wire4', 'to')) - t.getCenter(plug('wire1', 'to')),
    );
    await t.pump();
  }

  Future<void> tap(String text) async {
    await t.ensureVisible(find.text(text));
    await t.tap(find.text(text));
    await t.pump();
  }

  Future<void> addSound() async {
    await tap(hearing);
    await t.pump(preparation);
    await t.pump();
  }
}

double amps(SceneSession session) =>
    (session.amps as Quantity).value.toDouble();

Part wired(SceneSession session, String wire, String side, Object end) =>
    Part('wire@1', {...session.parts[wire]!.inputs, side: end});

Finder reading(String text) => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics && (widget.properties.value?.contains(text) ?? false),
);

void main() {
  group('circuit', () {
    test('follows Ohm’s law around the starting loop', () {
      final session = newBench();
      expect(amps(session), closeTo(2, 1e-9));
      session.edit({'dial': dialAt(5)});
      expect(amps(session), closeTo(1, 1e-9));
      expect(
        (session.read('lamp', 'power') as Quantity).value,
        closeTo(1, 1e-9),
      );
    });

    test('solves a wiring nobody prepared', () {
      // The lantern moves in parallel with the dial: 2 Ω beside 1 Ω.
      final session = newBench();
      session.edit({
        'wire2': wired(session, 'wire2', 'to', const Ref('meter', 'right')),
        'wire3': wired(session, 'wire3', 'to', const Ref('dial', 'left')),
        'wire5': Part('wire@1', const {
          'hue': 4,
          'from': Ref('lamp', 'right'),
          'to': Ref('meter', 'right'),
        }),
        'circuit': circuitOf([for (var i = 1; i <= 5; i++) 'wire$i'], next: 6),
      });
      expect(amps(session), closeTo(9, 1e-9));
      expect(
        (session.read('lamp', 'power') as Quantity).value,
        closeTo(36, 1e-9),
      );
    });

    test('an open loop reads zero and reversed leads read below zero', () {
      final session = newBench();
      session.edit({
        'wire1': wired(session, 'wire1', 'to', {'x': .5, 'y': .5}),
      });
      expect(amps(session), 0);
      final reversed = newBench();
      reversed.edit({
        'wire1': wired(reversed, 'wire1', 'from', const Ref('battery', 'left')),
        'wire4': wired(reversed, 'wire4', 'to', const Ref('battery', 'right')),
      });
      expect(amps(reversed), closeTo(-2, 1e-9));
    });

    test('a short circuit has no reading, but the dial still does', () {
      final session = newBench();
      session.edit({
        'wire1': wired(session, 'wire1', 'to', const Ref('battery', 'left')),
      });
      expect((session.amps as Problem).message, shortCircuit);
      expect(session.read('dial', 'resistance'), const Quantity(2, 'Ω'));
    });

    test('a bypassed meter leaves the lantern with its answer', () {
      final session = newBench();
      session.edit({
        'wire5': Part('wire@1', const {
          'hue': 4,
          'from': Ref('meter', 'left'),
          'to': Ref('meter', 'right'),
        }),
        'circuit': circuitOf([for (var i = 1; i <= 5; i++) 'wire$i'], next: 6),
      });
      expect((session.amps as Problem).message, bypassed);
      expect(
        (session.read('lamp', 'power') as Quantity).value,
        closeTo(4, 1e-9),
      );
    });

    test('the pitch clamps and refuses another unit', () {
      final session = newBench();
      session.edit({'tone': toneOnMeter()});
      Object hertz() => session.read('tone', 'hertz');
      expect((hertz() as Quantity).value, closeTo(440, 1e-9));
      session.edit({
        'dial': dialAt(1),
        'wire2': wired(session, 'wire2', 'to', const Ref('lamp', 'left')),
      });
      expect(amps(session), closeTo(6, 1e-9));
      expect((hertz() as Quantity).value, 660);
      expect(session.read('tone', 'edge'), 'above');
      session.edit({
        'tone': Part('pitch@1', {
          ...toneOnMeter().inputs,
          'input': const Ref('dial', 'resistance'),
        }),
      });
      expect(hertz(), isA<Problem>());
    });

    test('measurements survive undo and stay with their wiring', () {
      final session = newBench();
      final turned = session.edit({'dial': dialAt(5)});
      session.undo(turned);
      expect(session.ohms, 2);
      expect(session.runs.single, [
        [2, closeTo(2, 1e-9)],
        [5, closeTo(1, 1e-9)],
      ]);
      session.edit({
        'wire2': wired(session, 'wire2', 'to', const Ref('lamp', 'left')),
      });
      expect(session.runs, hasLength(2));
      expect(session.runs.last.single, [2, closeTo(3, 1e-9)]);
    });
  });

  testWidgets('meter, graph and dial move together before the dial is let go', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    expect(find.textContaining('The meter reads'), findsNothing);
    expect(reading('The meter reads 2.00 A with the dial at 2.0 Ω.'), findsOne);
    final gesture = await host.hold();
    expect(reading('dial at 2.0 Ω'), findsNothing);
    expect(host.saves, isEmpty);
    await gesture.up();
    await t.pump();
    expect(host.saves, hasLength(1));
    final session = host.saved;
    expect(session.ohms, greaterThan(2));
    expect(amps(session), closeTo(6 / (session.ohms + 1), 1e-9));
    expect(session.runs.single.last, [
      session.ohms,
      closeTo(amps(session), 1e-9),
    ]);
    expect(host.tones, isEmpty);
  });

  testWidgets('a canceled pointer restores the dial', (t) async {
    final host = Host(t);
    await host.open();
    final gesture = await host.hold();
    await gesture.cancel();
    await t.pump();
    expect(reading('dial at 2.0 Ω'), findsOne);
    expect(host.saves, isEmpty);
  });

  testWidgets('a late sound waits for the dial and then uses its setting', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    await host.tap(hearing);
    final gesture = await host.hold();
    await t.pump(preparation);
    expect(find.text(waiting), findsOne);
    expect(find.text('Listen'), findsNothing);
    await gesture.up();
    await t.pump();
    expect(find.text('Listen'), findsOne);
    expect(host.tones, isEmpty, reason: 'sound needs an explicit Listen');

    await host.tap('Listen');
    final expected = 220 + 110 * amps(host.saved);
    expect(host.tones.single, closeTo(expected, 1e-6));
  });

  testWidgets('a remark about an old reading is dropped, a fresh one lands', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    await host.tap(looking);
    await host.turn();
    await t.pump(preparation);
    await t.pump();
    expect(find.text(outdated), findsOne);
    expect(host.saved.parts.containsKey('remark'), isFalse);

    await host.tap(looking);
    await t.pump(preparation);
    await t.pump();
    expect(find.textContaining('and why?'), findsOne);
    await host.turn();
    expect(find.textContaining('About your earlier setup'), findsOne);
  });

  testWidgets('stopping the tutor delivers nothing later', (t) async {
    final host = Host(t);
    await host.open();
    await host.tap(hearing);
    await host.tap('Stop');
    await t.pump(preparation);
    expect(find.text(stopped), findsOne);
    expect(find.text('Listen'), findsNothing);
    expect(host.saves, isEmpty);
  });

  testWidgets('sound follows the meter, mutes and leaves without other work', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    await host.addSound();
    await host.tap('Listen');
    expect(host.tones.single, closeTo(440, 1e-6));
    final gesture = await host.hold();
    expect(host.tones.last, lessThan(440));
    await gesture.up();
    await t.pump();
    await host.tap('Mute');
    expect(host.tones.last, isNull);
    await host.tap('Listen');

    final before = host.saved;
    await host.tap('Remove sound');
    expect(host.tones.last, isNull);
    final after = host.saved;
    expect(after.parts.containsKey('tone'), isFalse);
    expect(after.ohms, before.ohms);
    expect(after.runs, before.runs);
    expect(find.text(hearing), findsOne);
  });

  testWidgets('leaving the app or closing the bench silences the sound', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    await host.addSound();
    await host.tap('Listen');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(host.tones.last, isNull);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await host.tap('Listen');
    expect(host.tones.last, isNotNull);
    await t.pumpWidget(const SizedBox());
    expect(host.tones.last, isNull);
  });

  testWidgets('losing the sound device turns listening off', (t) async {
    final host = Host(t);
    const key = ValueKey('bench');
    await host.open(key: key);
    await host.addSound();
    await host.tap('Listen');
    await host.open(key: key, audible: false);
    expect(find.text('Mute'), findsNothing);
    expect(find.textContaining('Sound can’t be played here'), findsOne);
    expect(
      t.widget<ButtonStyleButton>(find.bySubtype<FilledButton>()).enabled,
      isFalse,
    );
  });

  testWidgets('a short circuit silences the sound and can be rewired', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    await host.addSound();
    await host.tap('Listen');
    await host.shortCircuit();
    expect(find.textContaining(shortCircuit), findsOne);
    expect(host.tones.last, isNull);
    expect(find.textContaining('Silent'), findsOne);

    // Everything still moves, and undo leads back out.
    await host.turn();
    expect(host.saved.ohms, greaterThan(2));
    await host.tap('Undo');
    await host.tap('Undo');
    expect(reading('reads 2.00 A'), findsOne);
    expect(host.tones.last, closeTo(440, 1e-6));
  });

  testWidgets('a plug previews its connection before it is dropped', (t) async {
    final host = Host(t);
    await host.open();
    final from = t.getCenter(host.plug('wire2', 'to'));
    final to = t.getCenter(host.plug('wire3', 'from'));
    final gesture = await t.startGesture(from);
    await gesture.moveTo(Offset.lerp(from, to, .5)!);
    await t.pump();
    expect(reading('reads 0 A'), findsOne);
    await gesture.moveTo(to);
    await t.pump();
    expect(reading('reads 3.00 A'), findsOne);
    expect(host.saves, isEmpty);
    await gesture.up();
    await t.pump();
    expect(host.saved.end('wire2', 'to'), const Ref('lamp', 'left'));
  });

  testWidgets('a wire can be moved, dropped back and removed by keyboard', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    Future<void> press(LogicalKeyboardKey key) async {
      await t.sendKeyEvent(key);
      await t.pump();
    }

    Focus.of(
      t.element(
        find
            .descendant(
              of: host.plug('wire2', 'to'),
              matching: find.byType(MouseRegion),
            )
            .first,
      ),
    ).requestFocus();
    await t.pump();
    await press(LogicalKeyboardKey.enter);
    expect(find.textContaining('wire picked up'), findsOne);
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.escape);
    expect(host.saves, isEmpty);
    expect(reading('reads 2.00 A'), findsOne);

    await press(LogicalKeyboardKey.enter);
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.enter);
    expect(host.saved.end('wire2', 'to'), const Ref('lamp', 'left'));
    await press(LogicalKeyboardKey.delete);
    expect(host.saved.wires, isNot(contains('wire2')));
    expect(reading('reads 0 A'), findsOne);
    await host.tap('Undo');
    expect(host.saved.wires, contains('wire2'));
  });

  testWidgets('tapping a plug and a terminal connects them on a phone', (
    t,
  ) async {
    final host = Host(t);
    await host.open(size: phone);
    await t.ensureVisible(host.dial);
    await t.pump();
    await t.tap(host.plug('wire2', 'to'));
    await t.pump();
    await t.tap(find.byKey(const ValueKey(Ref('lamp', 'left'))));
    await t.pump();
    expect(host.saved.end('wire2', 'to'), const Ref('lamp', 'left'));

    await host.tap('Add a wire');
    expect(host.saved.wires, hasLength(5));
    expect(host.saved.nextWire, 6);
  });

  testWidgets('a quick stroke sketches every column and is one undo', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    expect(find.textContaining('turn the dial to plot'), findsOneWidget);
    expect(find.text('Your sketch'), findsOneWidget);
    expect(find.text('Measured'), findsOneWidget);
    final clear = find.widgetWithText(TextButton, 'Clear sketch');
    expect(t.widget<TextButton>(clear).onPressed, isNull);
    final graph = find.bySemanticsLabel(RegExp('^Graph of current'));
    final plot = t.getRect(graph);
    final gesture = await t.startGesture(plot.centerLeft + const Offset(32, 0));
    await t.pump();
    expect(
      t.getRect(graph),
      plot,
      reason: 'The first mark must not move the axes',
    );
    await gesture.moveTo(plot.centerRight - const Offset(14, -60));
    await gesture.up();
    await t.pump();
    expect(
      host.saved.marks.keys,
      unorderedEquals(List.generate(10, (i) => i + 1)),
    );
    expect(host.saved.ohms, 2);
    expect(t.widget<TextButton>(clear).onPressed, isNotNull);
    await host.tap('Undo');
    expect(host.saved.marks, isEmpty);
  });

  testWidgets('choose a current target, ask for hints, check and rewire', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    Future<void> increase(int steps) async {
      Focus.of(
        t.element(find.bySemanticsLabel('Resistance dial')),
      ).requestFocus();
      await t.pump();
      for (var i = 0; i < steps; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pump();
      }
    }

    await increase(1);
    await host.tap('Try a target');
    await host.tap('Check reading');
    expect(find.textContaining('still too high'), findsOneWidget);
    await host.tap('Give me a hint');
    expect(find.textContaining('dial and the lamp'), findsOneWidget);
    await host.tap('Show the calculation');
    expect(find.textContaining('Divide 6 V by 1 A'), findsOneWidget);
    await increase(5);
    expect(host.saved.ohms, 5);
    await host.tap('Check reading');
    expect(find.text('You set the current to 1 A.'), findsOneWidget);
    await host.tap('Another target');
    expect(find.textContaining('exactly 1.5 A'), findsOneWidget);
    await host.shortCircuit();
    expect(find.text('Check reading'), findsNothing);
    expect(find.text('Try a target'), findsNothing);
  });

  testWidgets(
    'the comparison uses the learner’s sketch and the matching reading',
    (t) async {
      final host = Host(t);
      await host.open();
      Focus.of(
        t.element(find.bySemanticsLabel(RegExp('^Graph of current'))),
      ).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.pump();
      Focus.of(
        t.element(find.bySemanticsLabel('Resistance dial')),
      ).requestFocus();
      await t.pump();
      for (var i = 0; i < 6; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pump();
      }
      expect(
        find.textContaining('At 5 Ω your sketch is 1.25 A above'),
        findsOneWidget,
      );
      await host.tap('Clear sketch');
      expect(find.textContaining('1.25 A above'), findsNothing);
    },
  );

  testWidgets('the graph can be sketched by keyboard', (t) async {
    final host = Host(t);
    await host.open();
    final plot = find.bySemanticsLabel(RegExp('^Graph of current'));
    Focus.of(t.element(plot)).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pump();
    expect(host.saved.marks, {5: 2.25});
  });

  testWidgets('screen readers can turn the dial and hear its value', (t) async {
    final handle = t.ensureSemantics();
    final host = Host(t);
    await host.open();
    final node = t.getSemantics(find.bySemanticsLabel('Resistance dial'));
    expect(node.value, '2.0 ohms');
    t.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.increase,
        viewId: t.view.viewId,
        nodeId: node.id,
      ),
    );
    await t.pump();
    expect(host.saved.ohms, 2.5);
    expect(
      t.getSemantics(find.bySemanticsLabel('Coral wire, first end')).value,
      'On battery plus',
    );
    handle.dispose();
  });

  testWidgets('a saved bench reopens with its work and silent sound', (
    t,
  ) async {
    final host = Host(t);
    await host.open();
    await host.addSound();
    await host.tap('Listen');
    await host.turn();
    final scene = host.saves.last;
    final ohms = host.saved.ohms;
    host.tones.clear();
    await host.open(scene: scene);
    expect(host.tones.whereType<double>(), isEmpty);
    expect(find.text('Listen'), findsOne);
    expect(reading('dial at ${ohms.toStringAsFixed(1)} Ω'), findsWidgets);
    await host.tap('Undo');
    expect(host.saved.ohms, 2);
  });

  for (final (name, scene) in [
    ('text that is not a scene', 'not json'),
    ('another subject', SceneSession(benchDefinitions, const {}).save()),
    (
      'an unavailable version',
      newBench().save().replaceAll('battery@1', 'battery@2'),
    ),
    (
      'a dial beyond its range',
      (newBench()..edit({'dial': dialAt(900)})).save(),
    ),
    (
      'a painful pitch',
      (newBench()..edit({
            'tone': Part('pitch@1', {
              ...toneOnMeter().inputs,
              'to': const Quantity(18000, 'Hz'),
            }),
          }))
          .save(),
    ),
  ]) {
    testWidgets('refuses $name and only replaces it when asked', (t) async {
      final host = Host(t);
      await host.open(scene: scene);
      expect(find.text(refused), findsOne);
      await host.turn();
      await host.addSound();
      expect(host.saves, isEmpty);

      await host.tap('Keep this bench instead');
      expect(host.saved.ohms, greaterThan(2));
      expect(find.text('Keep this bench instead'), findsNothing);
      await host.tap('Undo');
      expect(host.saves, hasLength(2));
    });
  }

  testWidgets('a read-only bench shows the work and accepts no change', (
    t,
  ) async {
    final source = newBench()
      ..edit({
        'dial': dialAt(5),
        'guess': sketchOf(const {2: 3}),
        'tone': toneOnMeter(),
        'remark': Part('remark@1', const {'text': 'Hello', 'about': ''}),
      });
    final host = Host(t);
    await host.open(size: phone, scene: source.save(), readOnly: true);
    expect(reading('reads 1.00 A'), findsOne);
    expect(find.textContaining('330 Hz'), findsOne);
    expect(find.text('Read only'), findsOne);
    expect(find.bySubtype<ButtonStyleButton>(), findsNothing);

    // A touch that starts on the dial scrolls like any other.
    final before = t.getCenter(host.dial).dy;
    await t.drag(host.dial, const Offset(0, -120), warnIfMissed: false);
    await t.pump();
    expect(t.getCenter(host.dial).dy, lessThan(before - 60));
    await t.tap(host.plug('wire2', 'to'), warnIfMissed: false);
    for (final key in [
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.delete,
    ]) {
      await t.sendKeyEvent(key);
    }
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pump();
    expect(reading('reads 1.00 A'), findsOne);
    expect(host.saves, isEmpty);
    expect(host.tones, isEmpty);
  });

  testWidgets('switching to read-only drops unfinished work and sound', (
    t,
  ) async {
    final host = Host(t);
    const key = ValueKey('bench');
    await host.open(key: key);
    await host.addSound();
    await host.tap('Listen');
    await host.tap(looking);
    final saves = host.saves.length;
    final gesture = await host.hold();
    await host.open(key: key, readOnly: true);
    expect(host.tones.last, isNull);
    expect(reading('dial at 2.0 Ω'), findsOne);
    await gesture.up();
    await t.pump(preparation);
    expect(host.saves, hasLength(saves));
    expect(find.textContaining('and why?'), findsNothing);

    await host.open(key: key);
    await host.turn();
    expect(host.saves, hasLength(saves + 1));
  });

  for (final dark in [false, true]) {
    for (final size in [
      desktop,
      const Size(900, 640),
      phone,
      const Size(320, 640),
    ]) {
      testWidgets('fits $size, dark: $dark, with large text and motion', (
        t,
      ) async {
        final host = Host(t);
        await host.open(size: size, dark: dark, still: false, text: 1.5);
        await host.addSound();
        await t.pump(const Duration(seconds: 1));
        expect(t.takeException(), isNull);
        expect(find.text('Listen'), findsOne);
      });
    }
  }
}
