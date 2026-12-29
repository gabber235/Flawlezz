import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'art.dart';
import 'take.dart';

/// Whether there is anything on [take] to show someone.
bool hasWork(NetworkTake take) =>
    !take.sketch || take.ink.isNotEmpty || take.notes.isNotEmpty;

/// All of [take] as a PNG, whichever part of it is on screen. A small drawing
/// is enlarged, so that it is as easy to read as a large one.
Future<Uint8List> snapshot(NetworkTake take) async {
  const longest = 1400.0;
  final view = NetworkView(take);
  final area = view.bounds.inflate(36);
  final scale = math.min(2.0, longest / math.max(area.width, area.height));
  final size = Size(
    (area.width * scale).ceilToDouble(),
    (area.height * scale).ceilToDouble(),
  );
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(mat, BlendMode.src);
  MatArt(
    view,
    -area.topLeft * scale,
    scale,
    path: take.route,
  ).paint(canvas, size);
  final drawing = recorder.endRecording();
  final image = await drawing.toImage(size.width.toInt(), size.height.toInt());
  final bytes = await image.toByteData(format: ImageByteFormat.png);
  drawing.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}
