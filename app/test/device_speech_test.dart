import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/app_speech.dart';
import 'package:learner/device_speech_local.dart';
import 'package:learner/speech_model.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

class _Recorder extends RecordPlatform {
  final sound = StreamController<Uint8List>();
  bool allowed = true;
  int stops = 0;

  @override
  Future<void> create(String recorderId) async {}
  @override
  Future<bool> hasPermission(String recorderId, {bool request = true}) async =>
      allowed;
  @override
  Future<Stream<Uint8List>> startStream(
    String recorderId,
    RecordConfig config,
  ) async => sound.stream;
  @override
  Future<String?> stop(String recorderId) async {
    stops++;
    return null;
  }

  final stopped = StreamController<RecordStop>.broadcast();
  @override
  Stream<RecordStop> onStopped(String recorderId) => stopped.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('the speech model', () {
    late Directory home;
    late HttpServer server;
    final bytes = Uint8List.fromList([
      for (var i = 0; i < 9 << 20; i++) (i * 31) & 255,
    ]);
    final asked = <String?>[];
    var cut = false, damage = false, stall = false;

    setUp(() async {
      asked.clear();
      cut = damage = stall = false;
      home = await Directory.systemTemp.createTemp('speech-model');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final range = request.headers.value('range');
        asked.add(range);
        final from = range == null
            ? 0
            : int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
        final response = request.response..statusCode = from == 0 ? 200 : 206;
        final part = Uint8List.fromList(bytes.sublist(from));
        if (damage) part[5] ^= 1;
        if (stall) {
          response.contentLength = part.length;
          response.add(part.sublist(0, 6 << 20));
          await response.flush();
          return;
        }
        if (cut) {
          response.contentLength = part.length;
          final socket = await response.detachSocket();
          socket.add(part.sublist(0, 6 << 20));
          await socket.flush();
          await socket.close();
          return;
        }
        response.add(part);
        await response.close();
      });
    });
    tearDown(() async {
      await server.close(force: true);
      await home.delete(recursive: true);
    });

    SpeechModel model() =>
        SpeechModel(Uri.parse('http://127.0.0.1:${server.port}/'), [
          (
            name: 'encoder',
            size: bytes.length,
            sha256: '${sha256.convert(bytes)}',
          ),
        ]);
    Directory folder() => Directory('${home.path}/model');

    // The test binding answers every request itself.
    Future<T> real<T>(Future<T> Function() run) =>
        HttpOverrides.runZoned(run, createHttpClient: null);

    test(
      'goes on where a broken download stopped',
      () => real(() async {
        cut = true;
        await expectLater(
          model().install(folder(), (_) {}),
          throwsA(ModelFailure.stopped),
        );
        expect(folder().existsSync(), isFalse);

        cut = false;
        final parts = <double>[];
        await model().install(folder(), parts.add);
        expect(asked, [null, startsWith('bytes=')]);
        expect(asked.last, isNot('bytes=0-'));
        expect(parts.last, 1);
        expect(File('${folder().path}/encoder').readAsBytesSync(), bytes);

        await model().install(folder(), (_) => fail('It is here already'));
        expect(asked, hasLength(2));
      }),
    );

    test(
      'giving up stops the download, and it goes on later',
      () => real(() async {
        stall = true;
        final recognizer = LocalRecognizer(model(), folder: folder());
        await expectLater(
          recognizer.prepare((_) => recognizer.giveUp()),
          throwsA(isA<PlatformException>()),
        );
        expect(folder().existsSync(), isFalse);
        final had = File('${folder().path}.partial/encoder').lengthSync();
        expect(had, inExclusiveRange(0, bytes.length));

        stall = false;
        // There is no engine here, so only the download can succeed.
        await expectLater(
          recognizer.prepare((_) {}),
          throwsA(isA<PlatformException>()),
        );
        expect(asked, [null, 'bytes=$had-']);
        expect(folder().existsSync(), isTrue);
      }),
    );

    test(
      'a damaged file is removed and asked for again',
      () => real(() async {
        damage = true;
        await expectLater(
          model().install(folder(), (_) {}),
          throwsA(ModelFailure.damaged),
        );
        damage = false;
        await model().install(folder(), (_) {});
        expect(asked, [null, null]);
        expect(folder().existsSync(), isTrue);
      }),
    );
  });

  group('the microphone', () {
    test('keeps samples whole however the sound is cut', () async {
      final recorder = _Recorder();
      final heard = <int>[];
      var lost = 0;
      final open = await ComputerMicrophone(
        recorder,
      ).open(heard.addAll, lost: () => lost++, record: true);
      final sound = Uint8List.sublistView(
        Int16List.fromList([1, -2, 300, -400]),
      );
      recorder.sound
        ..add(sound.sublist(0, 3))
        ..add(sound.sublist(3, 4))
        ..add(sound.sublist(4));
      await pumpEventQueue();
      expect(heard, [1, -2, 300, -400]);
      final recording = await open.close();
      expect(recording?.type, 'audio/wav');
      expect(recording?.bytes.sublist(44), sound);
      expect(recorder.stops, 1);
      expect(lost, 0);
    });

    test('tells when it is gone, and when it is not allowed', () async {
      final recorder = _Recorder();
      var lost = 0;
      await ComputerMicrophone(
        recorder,
      ).open((_) {}, lost: () => lost++, record: false);
      recorder.stopped.add(const RecordStop(reason: RecordStopReason.error));
      await recorder.sound.close();
      await pumpEventQueue();
      expect(lost, 1);
      recorder.allowed = false;
      await expectLater(
        ComputerMicrophone(recorder).open((_) {}, lost: () {}, record: false),
        throwsA(MicrophoneFailure.denied),
      );
    });
  });

  test('a long recording gets smaller, and one that is too long stays', () {
    Int16List minutes(double count) =>
        Int16List((count * 60 * speechRate).round())..fillRange(0, 9, 100);
    int rateOf(Uint8List wav) =>
        ByteData.sublistView(wav).getUint32(24, Endian.little);
    final short = spokenWav([minutes(1), minutes(1)])!;
    expect(rateOf(short.bytes), speechRate);
    final long = spokenWav([minutes(2), minutes(2)])!;
    expect(rateOf(long.bytes), speechRate ~/ 2);
    expect(long.bytes.length, lessThan(5 << 20));
    expect(spokenWav([minutes(6)]), isNull);
    expect(spokenWav([]), isNull);
  });
}
