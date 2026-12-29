import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/kept_words.dart';
import 'package:material_ui/material_ui.dart';

/// A device that finishes a write only when told to.
class _Slow extends Fake implements FlutterSecureStorage {
  final values = <String, String>{};
  final writes = <(String, Completer<void>)>[];

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    final done = Completer<void>();
    writes.add((value!, done));
    await done.future;
    values[key] = value;
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values.remove(key);
}

void main() {
  late _Slow device;
  late TextEditingController draft;
  late KeptWords words;
  setUp(() {
    device = _Slow();
    draft = TextEditingController();
  });

  testWidgets('a slow device writes only the latest words, and leaving waits '
      'no longer than once', (t) async {
    words = KeptWords(device, 'a', draft, () => 'lesson');
    for (var i = 0; i < 20; i++) {
      draft.text += ' word';
      await t.pump(const Duration(seconds: 1));
    }
    // Each write is given up after its time, and none waits behind another.
    expect(device.writes.length, lessThan(6));
    var left = false;
    unawaited(words.save().then((_) => left = true));
    await t.pump(KeptWords.patience);
    expect(left, isTrue);
    words.dispose();
    await t.pump(KeptWords.patience);
  });

  testWidgets('a late write does not bring back what was erased', (t) async {
    words = KeptWords(device, 'a', draft, () => 'lesson');
    draft.text = 'secret';
    await t.pump(KeptWords.pace);
    expect(device.writes, hasLength(1));
    words.dispose();
    final erased = KeptWords.erase(device, 'a');
    await t.pump(KeptWords.patience);
    device.writes.single.$2.complete();
    await erased;
    expect(device.values, isEmpty);
  });

  testWidgets('words begun in the meantime are left alone', (t) async {
    device.values['a'] = '{"about":"lesson","text":"old"}';
    words = KeptWords(device, 'a', draft, () => 'lesson');
    final kept = words.restore();
    draft.text = 'new';
    expect(await kept, isNull);
    words.dispose();
  });
}
