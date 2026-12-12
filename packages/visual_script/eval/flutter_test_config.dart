import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/test_fonts.dart';

/// Loads the kit's fonts so goldens show real text, not test boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadStageFonts('../visual_kit/fonts');
  await testMain();
}
