import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learner/mac_store.dart';

/// Asks for the password when another build saved the value, as macOS does for
/// an app that Apple does not know.
class _Keychain extends Fake implements FlutterSecureStoragePlatform {
  final kept = <String, ({String value, String by})>{};
  String build = '1';
  int questions = 0;
  bool denied = false;

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async {
    final item = kept[key];
    if (item == null || item.by == build) return item?.value;
    questions++;
    if (denied) throw PlatformException(code: 'denied');
    return item.value;
  }

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async => kept[key] = (value: value, by: kept[key]?.by ?? build);

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async => kept.remove(key);
}

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('mac-store'));
  tearDown(() => folder.deleteSync(recursive: true));

  late _Keychain keychain;
  setUp(() => keychain = _Keychain());

  MacStore open() => MacStore(
    () async => Directory('${folder.path}/app'),
    keychain: keychain,
    isSignIn: (key) => key == 'sign-in',
    build: () async => keychain.build,
  );
  const none = <String, String>{};

  test('another build of the app finds what was kept', () async {
    final store = open();
    expect(await store.read(key: 'session', options: none), isNull);
    // Not awaited one by one: the app types ahead of the disk.
    await Future.wait([
      store.write(key: 'session', value: 'token', options: none),
      store.write(key: 'draft', value: 'Why ‘half’?\n½', options: none),
      store.write(key: 'draft', value: 'Why a quarter?', options: none),
      store.write(key: 'old', value: 'x', options: none),
      store.delete(key: 'old', options: none),
    ]);
    expect(await open().readAll(options: none), {
      'session': 'token',
      'draft': 'Why a quarter?',
    });
  });

  test('the sign-in is only in the Keychain', () async {
    final store = open();
    await store.write(key: 'sign-in', value: 'secret', options: none);
    await store.write(key: 'draft', value: 'Why?', options: none);
    expect(keychain.kept.keys, ['sign-in']);
    expect(await store.readAll(options: none), {'draft': 'Why?'});
    for (final file in folder.listSync(recursive: true).whereType<File>()) {
      expect(file.readAsStringSync(), isNot(contains('secret')));
    }
    await store.delete(key: 'sign-in', options: none);
    expect(await store.read(key: 'sign-in', options: none), isNull);
    expect(keychain.kept, isEmpty);
  });

  test('macOS asks once for each update', () async {
    await open().write(key: 'sign-in', value: 'secret', options: none);
    for (final build in ['1', '2', '3']) {
      keychain
        ..build = build
        ..questions = 0;
      for (var start = 0; start < 3; start++) {
        final store = open();
        expect(
          await Future.wait([
            store.read(key: 'sign-in', options: none),
            store.read(key: 'sign-in', options: none),
          ]),
          ['secret', 'secret'],
        );
      }
      expect(keychain.questions, build == '1' ? 0 : 1);
    }
  });

  test('a refused question keeps the sign-in and can be asked again', () async {
    await open().write(key: 'sign-in', value: 'secret', options: none);
    keychain
      ..build = '2'
      ..denied = true;
    final store = open();
    await expectLater(
      store.read(key: 'sign-in', options: none),
      throwsA(isA<PlatformException>()),
    );
    keychain.denied = false;
    expect(await store.read(key: 'sign-in', options: none), 'secret');
  });

  for (final (damage, bytes) in [
    ('cut off', '{"sess'.codeUnits),
    ('of another shape', '[]'.codeUnits),
    ('not text', [0xff, 0xfe]),
  ]) {
    test('a file that is $damage starts empty and can be written', () async {
      await open().write(key: 'session', value: 'token', options: none);
      folder
          .listSync(recursive: true)
          .whereType<File>()
          .single
          .writeAsBytesSync(bytes);
      final store = open();
      expect(await store.read(key: 'session', options: none), isNull);
      await store.write(key: 'session', value: 'new', options: none);
      expect(await open().read(key: 'session', options: none), 'new');
    });
  }

  test(
    'a write that fails is reported and leaves the next one alone',
    () async {
      final blocked = File('${folder.path}/app')
        ..writeAsStringSync('in the way');
      final store = open();
      await expectLater(
        store.write(key: 'session', value: 'token', options: none),
        throwsA(isA<FileSystemException>()),
      );
      blocked.deleteSync();
      await store.write(key: 'session', value: 'token', options: none);
      expect(await open().read(key: 'session', options: none), 'token');
    },
  );
}
