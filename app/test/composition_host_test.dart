import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/main.dart';
import 'package:learner_ui/composition/audible_workbench.dart';
import 'package:learner_ui/composition/bench/circuit.dart';
import 'package:learner_ui/composition/experiments.dart';
import 'package:learner_ui/composition/network/desk.dart';
import 'package:learner_ui/composition/transfer.dart';
import 'package:learner_ui/composition/workbench.dart';
import 'package:material_ui/material_ui.dart';

class _Voice implements ToneVoice {
  final played = <double>[];
  bool closed = false;

  @override
  void tune(double hz) {
    expect(closed, isFalse);
    played.add(hz);
  }

  @override
  Future<void> close() async => closed = true;
}

void main() {
  test(
    'a long circuit session keeps the graph and recent undo in a small save',
    () {
      final session = newBench();
      for (var turn = 0; turn < 200; turn++) {
        session.edit({'dial': dialAt(2.0 + turn % 7)});
      }
      final encoded = benchCheckpoint(session);
      expect(utf8.encode(encoded).length, lessThanOrEqualTo(32768));
      final resumed = restoreBench(encoded)!;
      expect(resumed.runs, session.runs);
      expect(resumed.ohms, session.ohms);
      expect(resumed.history.length, lessThan(session.history.length));
      resumed.undo(resumed.history.last);
      expect(resumed.ohms, 2.0 + 198 % 7);
    },
  );

  test('a muted or closed bench never plays a late note', () async {
    final device = Completer<ToneVoice>();
    final voice = _Voice();
    BenchTone(() => device.future, () => fail('unexpected failure'))
      ..set(220)
      ..set(660)
      ..set(null);
    device.complete(voice);
    await Future<void>.delayed(Duration.zero);
    expect(voice.played, isEmpty);
    expect(voice.closed, isTrue);
  });

  test(
    'one voice follows the latest reading and stops on invalid input',
    () async {
      final voice = _Voice();
      final tone =
          BenchTone(() async => voice, () => fail('unexpected failure'))
            ..set(220)
            ..set(440);
      await Future<void>.delayed(Duration.zero);
      tone
        ..set(660)
        ..set(double.nan);
      expect(voice.played, [440, 660]);
      expect(voice.closed, isTrue);
    },
  );

  test('device failure falls back to the meter once', () async {
    var failures = 0;
    final tone = BenchTone(
      () async => throw StateError('offline'),
      () => failures++,
    );
    tone.set(440);
    await Future<void>.delayed(Duration.zero);
    tone.set(550);
    await Future<void>.delayed(Duration.zero);
    expect(failures, 1);
  });

  testWidgets('hiding the bench stops sound and cancels pending help', (
    t,
  ) async {
    final tones = <double?>[];
    final saves = <String>[];
    Future<void> show(bool visible) => t.pumpWidget(
      MaterialApp(
        home: TickerMode(
          enabled: visible,
          child: CircuitWorkbench(onTone: tones.add, onSave: saves.add),
        ),
      ),
    );
    Future<void> tap(String label) async {
      final item = find.text(label);
      await t.ensureVisible(item);
      await t.tap(item);
      await t.pump();
    }

    await show(true);
    await tap('Hear the current');
    await t.pump(const Duration(seconds: 3));
    await tap('Listen');
    expect(tones.last, isNotNull);
    await tap('Give me a hint');
    final before = saves.length;
    await show(false);
    expect(tones.last, isNull);
    await t.pump(const Duration(seconds: 3));
    await show(true);
    expect(saves, hasLength(before));
    expect(tones.last, isNull);
  });

  for (final experiment in Experiment.values) {
    testWidgets('open and close offline ${experiment.name}', (t) async {
      t.view
        ..physicalSize = const Size(375, 700)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      await t.pumpWidget(const Learner(auth: null));
      Future<void> choose(String label) async {
        await t.ensureVisible(find.text(label));
        await t.tap(find.text(label));
        // The bird keeps moving after the transition.
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      }

      await choose('Explore experiments');
      await choose(experiment.title);
      expect(
        find.byType(
          experiment == Experiment.network
              ? NetworkDesk
              : experiment.activity == null
              ? AudibleWorkbench
              : TransferWorkbench,
        ),
        findsOneWidget,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Try a sample lesson'), findsOneWidget);
    });
  }
}
