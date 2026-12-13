/// Visuals described as data: a tutor program returns a [Visual] and one
/// [Scene] per step, and the kit lays out, labels, animates and draws them.
///
/// The data classes share names with Flutter types (Axis, Rect, Circle), so
/// import this library with a prefix next to Flutter.
library;

export 'src/board/board.dart' show Board, FrameFunction;
export 'src/board/model.dart';
export 'src/board/resolve.dart' show Resolved, Handle;
export 'src/board/validate.dart' show checkVisual, checkScene;
export 'src/library/entry.dart';
