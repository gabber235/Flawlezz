import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/engine.dart';
import 'package:learner_ui/composition/network/art.dart';
import 'package:learner_ui/composition/network/take.dart';

NetworkTake connected() => NetworkTake()..demonstrate();

NetworkTake reopen(NetworkTake take) => NetworkTake.restore(
  jsonDecode(jsonEncode(take.save())) as Map<String, dynamic>,
);

void main() {
  group('resilience', () {
    test('without a route there is nothing to test or call resilient', () {
      final take = NetworkTake();
      expect(take.canChallenge, isFalse);
      expect(take.resilient, isFalse);
      expect(take.vulnerableCable, isNull);
      expect(take.breakRoute(), isNull);
      expect(take.canUndo, isFalse);
    });

    test('several cables in a row are no safer than one', () {
      final take = connected();
      expect(take.cables, hasLength(2));
      expect(take.resilient, isFalse);
      expect(take.vulnerableCable, 'Laptop~Server');
    });

    test('two ways that share one cable depend on that cable', () {
      final take = NetworkTake()
        ..add(Piece.server, const Offset(0, 200))
        ..add(Piece.server, const Offset(120, 0))
        ..connect('Laptop', 'Server')
        ..connect('Laptop', 'Server 2')
        ..connect('Server', 'Server 3')
        ..connect('Server 2', 'Server 3')
        ..connect('Server 3', 'Database');
      expect(take.vulnerableCable, 'Database~Server 3');
      expect(take.breakRoute(), 'Database~Server 3');
      expect(take.route, isEmpty);
    });

    test('a finding follows cables and power as they change', () {
      final take = connected()..connect('Laptop', 'Database');
      expect(take.resilient, isTrue);
      expect(take.vulnerableCable, isNull);
      take.power('Server');
      expect(take.resilient, isFalse);
      expect(take.vulnerableCable, 'Database~Laptop');
      take.undo();
      expect(take.resilient, isTrue);
    });

    test('a resilient network reroutes around the broken cable', () {
      final take = connected()..connect('Laptop', 'Database');
      expect(take.breakRoute(), 'Database~Laptop');
      expect(take.route, ['Laptop', 'Server', 'Database']);
      expect(take.resilient, isFalse);
    });

    test('breaking a cable is one tutor edit that undo repairs', () {
      final take = connected();
      final id = take.breakRoute()!;
      expect(take.route, isEmpty);
      expect(take.cables.where((c) => !c.enabled).single.id, id);
      expect(take.session.history, hasLength(2));
      expect(take.session.authorOf(id), Author.tutor);
      take.undo();
      expect(take.route, hasLength(3));
    });
  });

  group('backup', () {
    test('restores traffic, keeps the break and is undone as a whole', () {
      final take = connected();
      final broken = take.breakRoute()!;
      final before = take.devices.values.toList();
      expect(take.addBackup(), isTrue);
      expect(take.route, ['Laptop', 'Server 2', 'Database']);
      expect(take.session.authorOf('Server 2'), Author.tutor);
      expect(take.cables.singleWhere((c) => c.id == broken).enabled, isFalse);
      expect(take.resilient, isFalse, reason: 'only one way works so far');
      for (final d in before) {
        expect(take.devices[d.id], d);
        final apart = d.at - take.devices['Server 2']!.at;
        expect(apart.dx.abs() >= 174 || apart.dy.abs() >= 130, isTrue);
      }
      take.toggle(take.cables.singleWhere((c) => c.id == broken));
      expect(take.resilient, isTrue);
      take
        ..undo()
        ..undo();
      expect(take.devices, isNot(contains('Server 2')));
      expect(take.cables, hasLength(2));
      expect(take.route, isEmpty);
    });

    test('makes a working route resilient, once', () {
      final take = connected();
      expect(take.addBackup(), isTrue);
      expect(take.resilient, isTrue);
      final revision = take.session.revision;
      expect(take.addBackup(), isFalse);
      expect(take.session.revision, revision);
    });

    test('uses a spare server before bringing another', () {
      final take = connected()..add(Piece.server, const Offset(0, 220));
      expect(take.addBackup(), isTrue);
      expect(take.devices, hasLength(4));
      expect(take.resilient, isTrue);
    });

    test('passes over servers that are off or have a broken cable', () {
      final take = connected()
        ..add(Piece.server, const Offset(0, 220))
        ..add(Piece.server, const Offset(0, 360))
        ..connect('Laptop', 'Server 3')
        ..power('Server 2');
      take.toggle(take.cables.singleWhere((c) => c.id == 'Laptop~Server 3'));
      expect(take.addBackup(), isTrue);
      expect(take.devices, contains('Server 4'));
      expect(take.devices['Server 2']!.online, isFalse);
      expect(take.cables.where((c) => !c.enabled).single.id, 'Laptop~Server 3');
      expect(take.resilient, isTrue);
    });

    test('cannot help an end that is switched off', () {
      final take = connected()..power('Database');
      expect(take.addBackup(), isFalse);
      expect(take.devices, hasLength(3));
    });
  });

  group('saving', () {
    test('keeps the work, its authors, undo and unused names', () {
      final take = connected()
        ..note(Offset.zero, 'What if this breaks?')
        ..draw([Offset.zero, const Offset(30, 40)])
        ..add(Piece.server, const Offset(0, 220))
        ..remove('Server 2');
      final broken = take.breakRoute()!;
      take
        ..addBackup()
        ..undo();
      final copy = reopen(take);
      expect(copy.save(), take.save());
      expect(copy.notes, take.notes);
      expect(copy.ink, take.ink);
      expect(copy.session.authorOf(broken), Author.tutor);
      copy.add(Piece.server, const Offset(0, 220));
      expect(copy.devices, contains('Server 4'));
      copy.undo();
      copy.undo();
      expect(copy.route, ['Laptop', 'Server', 'Database']);
      while (copy.canUndo) {
        copy.undo();
      }
      expect(copy.cables, isEmpty);
      expect(copy.devices, hasLength(3));
    });

    test('a saved fork still avoids names from before the fork', () {
      final original = NetworkTake()
        ..add(Piece.server, Offset.zero)
        ..remove('Server 2');
      final copy = reopen(original.fork());
      expect(copy.canUndo, isFalse);
      copy.add(Piece.server, Offset.zero);
      expect(copy.devices, contains('Server 3'));
    });

    test('damaged data is refused with a conflict', () {
      final good = (connected()..note(Offset.zero, 'Hi')).save();
      Map<String, dynamic> scene(void Function(Map<String, dynamic>) damage) {
        final data = jsonDecode(good['scene']! as String);
        damage(data as Map<String, dynamic>);
        return {...good, 'scene': jsonEncode(data)};
      }

      Map<String, dynamic> parts(Map<String, dynamic> data) =>
          (data['scene'] as Map)['parts'] as Map<String, dynamic>;
      final cases = <String, Map<String, dynamic>>{
        'empty': {},
        'unknown version': {...good, 'version': 99},
        'text that is not a scene': {...good, 'scene': 'nope'},
        'bad counter': {
          ...good,
          'next': {'note-': 'two'},
        },
        'counter that would overwrite a note': {...good, 'next': {}},
        'no sender': scene((d) => parts(d).remove('sender')),
        'missing machine': scene((d) => parts(d).remove('Database')),
        'missing cable': scene((d) => parts(d).remove('Laptop~Server')),
        'reordered history': scene(
          (d) => d['history'] = (d['history'] as List).reversed.toList(),
        ),
      };
      for (final MapEntry(key: name, value: json) in cases.entries) {
        expect(
          () => NetworkTake.restore(json),
          throwsA(isA<SceneConflict>()),
          reason: name,
        );
      }
    });
  });

  test('off and unplugged look different', () async {
    Future<List<int>> pixels(NetworkTake take) async {
      final recorder = ui.PictureRecorder();
      MatArt(
        NetworkView(take),
        const Offset(330, 180),
        1,
      ).paint(Canvas(recorder), const Size(660, 360));
      final image = await recorder.endRecording().toImage(660, 360);
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    }

    // Between the two machines, away from the relay itself.
    Future<List<int>> cable(NetworkTake take) async {
      final all = await pixels(take);
      final wire = NetworkView(take).wires['Laptop~Server']!;
      final at = wire[18] + const Offset(330, 180);
      final i = (at.dy.round() * 660 + at.dx.round()) * 4;
      return all.sublist(i, i + 4);
    }

    final off = connected()..power('Server');
    final unplugged = connected()..breakRoute();
    expect((await cable(unplugged))[3], 0, reason: 'a gap');
    expect((await cable(off))[3], 255, reason: 'a whole cable');
    expect(await cable(off), isNot(await cable(connected())));
  });
}
