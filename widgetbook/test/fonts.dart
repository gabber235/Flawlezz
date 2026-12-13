import 'dart:io';

import 'package:flutter/services.dart';
import 'package:visual_kit/test_fonts.dart';

/// Loads the kit's stage fonts and the catalogue's own serif from disk.
Future<void> loadCatalogueFonts() async {
  await loadStageFonts('../packages/visual_kit/fonts');
  final serif = FontLoader('IBMPlexSerif');
  for (final f in ['Regular', 'Medium', 'Italic']) {
    serif.addFont(
      Future.value(
        ByteData.sublistView(
          File('fonts/IBMPlexSerif-$f.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await serif.load();
}
