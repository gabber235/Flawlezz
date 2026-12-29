// Recognizes real speech with the engine and the model that the app uses on
// Windows and Linux. It downloads the model (2.7 GB) unless SPEECH_MODEL names
// a folder that has it. SPEECH_ENGINE is the folder with the engine's
// libraries, and SPEECH_SOUND a WAV file of 16 kHz mono with English in it.
//
//   flutter test --no-pub tool/local_speech_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learner/device_speech_local.dart';
import 'package:learner/speech_model.dart';

void main() {
  test('speech is written down on this computer', () async {
    final set = Platform.environment;
    final recognizer = LocalRecognizer(
      SpeechModel.fluidSpeechPro,
      folder: Directory(
        set['SPEECH_MODEL'] ?? '${Directory.systemTemp.path}/speech-model',
      ),
      libraries: set['SPEECH_ENGINE'],
    );
    addTearDown(recognizer.close);
    final watch = Stopwatch()..start();
    await HttpOverrides.runZoned(
      () => recognizer.prepare((_) {}),
      createHttpClient: null,
    );
    // ignore: avoid_print
    print('ready in ${watch.elapsedMilliseconds} ms');
    final sound = File(set['SPEECH_SOUND']!).readAsBytesSync();
    for (var i = 0; i < 3; i++) {
      watch.reset();
      final text = await recognizer.write(sound);
      // ignore: avoid_print
      print('${watch.elapsedMilliseconds} ms: $text');
      expect(text.split(' ').length, greaterThan(3));
      if (set['SPEECH_TEXT'] case final wanted?) {
        expect(text.toLowerCase(), contains(wanted.toLowerCase()));
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
