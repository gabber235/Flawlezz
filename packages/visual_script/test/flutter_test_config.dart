import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the kit's fonts so goldens show real text, not test boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            File('../visual_kit/fonts/$f').readAsBytesSync(),
          ),
        ),
      );
    }
    await loader.load();
  }

  await load('packages/visual_kit/Fredoka', [
    'Fredoka-Medium.ttf',
    'Fredoka-SemiBold.ttf',
  ]);
  await load('packages/visual_kit/Lexend', [
    'Lexend-Regular.ttf',
    'Lexend-Medium.ttf',
  ]);
  await testMain();
}
