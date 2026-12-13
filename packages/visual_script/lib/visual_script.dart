/// Runs tutor-written visuals: compiles their Dart with dart_eval against
/// the kit's visual data model and hands the kit a board to show.
library;

export 'src/bridge.dart' show visualLibrary;
export 'src/guard.dart' show Guard, VisualTimeout;
export 'src/script.dart';
