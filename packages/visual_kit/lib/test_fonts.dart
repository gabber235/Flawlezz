/// Loads the stage fonts from disk for tests and tools that render without
/// the asset bundle (goldens, the eval). Apps get them from pubspec assets.
library;

import 'dart:io';

import 'package:flutter/services.dart';

/// Every bundled family and its files; keep in step with pubspec.yaml.
const stageFontFiles = {
  'Fredoka': ['Fredoka-Medium.ttf', 'Fredoka-SemiBold.ttf'],
  'Lexend': ['Lexend-Regular.ttf', 'Lexend-Medium.ttf'],
  'NotoSansFallback': ['NotoSans-Medium-Fallback.ttf'],
  'NotoSansMath': ['NotoSansMath-Fallback.otf'],
  'NotoSansKR': ['NotoSansKR-Hangul.otf'],
};

/// Loads every family in [stageFontFiles] from [fontsDir], the kit's
/// `fonts` folder.
Future<void> loadStageFonts(String fontsDir) async {
  for (final MapEntry(key: family, value: files) in stageFontFiles.entries) {
    final loader = FontLoader('packages/visual_kit/$family');
    for (final f in files) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(File('$fontsDir/$f').readAsBytesSync()),
        ),
      );
    }
    await loader.load();
  }
}
