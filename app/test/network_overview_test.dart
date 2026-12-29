import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/network/art.dart';
import 'package:learner_ui/composition/network/plane.dart';
import 'package:learner_ui/composition/network/recap.dart';
import 'package:learner_ui/composition/network/surface.dart';
import 'package:learner_ui/composition/network/take.dart';
import 'package:learner_ui/study.dart';
import 'package:material_ui/material_ui.dart';

const editorKey = Key('editor');

void main() {
  test('the close up matches the editor and the glide has exact ends', () {
    final plane = DeskPlane.arrange(const Size(1000, 580), [
      for (var i = 0; i < 5; i++)
        Rect.fromLTRB(-317.0 - i * 40, -146, 317, 143.0 + i * 30),
    ], 80);
    const editor = (offset: Offset(311, 402), scale: 1.7);
    for (var i = 0; i < 5; i++) {
      final near = plane.closeUp(i, editor);
      const rest = (offset: Offset(0, -90), scale: 1.0);
      for (final p in const [Offset.zero, Offset(-230, 62)]) {
        final seen = glide(near, rest, 0).after(plane.homes[i])(p);
        expect((seen - editor(p)).distance, lessThan(1e-6));
        final end = glide(near, rest, 1).after(plane.homes[i])(p);
        expect(
          (end - (plane.homes[i](p) + rest.offset)).distance,
          lessThan(1e-6),
        );
      }
    }
  });

  test('drawings fit their own cells at every size and count', () {
    for (final size in const [
      Size(320, 364),
      Size(700, 282),
      Size(1400, 900),
    ]) {
      for (var n = 1; n <= 9; n++) {
        final bounds = [
          for (var i = 0; i < n; i++)
            Rect.fromLTWH(-300, -100, 640 + i * 300, 260 + i * 90),
        ];
        final plane = DeskPlane.arrange(size, bounds, 80);
        for (var i = 0; i < n; i++) {
          final art = plane.homes[i].rect(bounds[i]), cell = plane.cells[i];
          expect(cell.expandToInclude(art), cell);
          expect(art.bottom, lessThanOrEqualTo(cell.bottom - 80));
          expect(cell.left, greaterThanOrEqualTo(0));
          expect(cell.right, lessThanOrEqualTo(size.width));
          expect(cell.bottom, lessThanOrEqualTo(plane.height));
          for (var j = 0; j < i; j++) {
            expect(cell.overlaps(plane.cells[j]), isFalse);
          }
        }
      }
    }
  });

  testWidgets('leaving and returning keep every pixel of the work in place', (
    t,
  ) async {
    final host = await _show(t);
    final editing = await pixels(t);
    host.wrapUp();
    await t.pump();
    expect(find.byKey(editorKey), findsNothing);
    expect(await difference(t, editing), lessThan(.001));
    await t.pump(const Duration(milliseconds: 390));
    expect(await difference(t, editing), greaterThan(.01));
    await t.pumpAndSettle();

    host.close(0);
    await t.pump();
    await t.pump(const Duration(milliseconds: 779));
    expect(find.byKey(editorKey), findsNothing);
    expect(await difference(t, editing), lessThan(.002));
    await t.pumpAndSettle();
    expect(find.byKey(editorKey), findsOneWidget);
    expect(await difference(t, editing), 0);
  });

  testWidgets('any version opens from its own place, without a cut', (t) async {
    final host = await _show(t);
    host.wrapUp();
    await t.pumpAndSettle();
    final resting = await pixels(t);
    await t.tap(find.byKey(const Key('open take 1')));
    // Let the ink response start before comparing the first frame.
    expect(host.index, 1);
    await t.pump();
    expect(await difference(t, resting), lessThan(.002));
    await t.pump(const Duration(milliseconds: 779));
    final arriving = await pixels(t);
    await t.pumpAndSettle();
    expect(find.byKey(editorKey), findsOneWidget);
    expect(await difference(t, arriving), lessThan(.002));
  });

  testWidgets('turning back midway continues from the same frame', (t) async {
    final host = await _show(t);
    host.wrapUp();
    await t.pump();
    await t.pump(const Duration(milliseconds: 260));
    final midway = await pixels(t);
    host.close(0);
    await t.pump();
    expect(await difference(t, midway), lessThan(.001));
    await t.pump(const Duration(milliseconds: 200));
    final returning = await pixels(t);
    host.close(1);
    await t.pump();
    // The grid may shift by part of a dot. The drawings may not.
    expect(await difference(t, returning), lessThan(.02));
    await t.pumpAndSettle();
    expect(find.byKey(editorKey), findsOneWidget);
  });

  testWidgets('nothing can be opened while the desk moves', (t) async {
    final host = await _show(t);
    host.wrapUp();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.byKey(const Key('open take 1')), warnIfMissed: false);
    expect(host.index, 0);
    expect(host.overview, isTrue);
    await t.pumpAndSettle();
  });

  testWidgets('reduced motion changes view at once', (t) async {
    final host = await _show(t, still: true);
    host.wrapUp();
    await t.pump();
    final first = await pixels(t);
    await t.pump(const Duration(milliseconds: 400));
    expect(await difference(t, first), 0);
    expect(find.text('Original route'), findsOneWidget);
    await t.tap(find.byKey(const Key('open take 1')));
    await t.pump();
    expect(find.byKey(editorKey), findsOneWidget);
  });

  testWidgets('many versions scroll on a phone and open from there', (t) async {
    final host = await _show(
      t,
      size: const Size(320, 420),
      count: 9,
      text: 1.8,
      index: 5,
    );
    host.wrapUp();
    await t.pumpAndSettle();
    final view = Offset.zero & const Size(320, 420);
    final current = find.byKey(const Key('open take 5'));
    expect(view.contains(t.getCenter(current)), isTrue);
    final last = find.byKey(const Key('open take 8'));
    await t.ensureVisible(last);
    await t.pumpAndSettle();
    await t.tap(last);
    await t.pumpAndSettle();
    expect(host.index, 8);
    expect(find.byKey(editorKey), findsOneWidget);
    host.wrapUp();
    await t.pumpAndSettle();
    expect(view.overlaps(t.getRect(last)), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('a resize during the move still arrives', (t) async {
    final host = await _show(t);
    host.wrapUp();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    t.view.physicalSize = const Size(400, 640);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open take 0')));
    await t.pumpAndSettle();
    expect(find.byKey(editorKey), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

Future<List<int>> pixels(WidgetTester t) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('frame')),
  );
  return (await t.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
}

/// The share of pixels that visibly differ from [before].
Future<double> difference(WidgetTester t, List<int> before) async {
  final now = await pixels(t);
  var changed = 0;
  for (var i = 0; i < now.length; i += 4) {
    final d = [
      for (var c = 0; c < 3; c++) (now[i + c] - before[i + c]).abs(),
    ].reduce(math.max);
    if (d > 24) changed++;
  }
  return changed / (now.length / 4);
}

Future<_HostState> _show(
  WidgetTester t, {
  Size size = const Size(1000, 580),
  int count = 2,
  int index = 0,
  bool still = false,
  double text = 1,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: const Study(true).theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: still,
          textScaler: TextScaler.linear(text),
        ),
        child: child!,
      ),
      home: _Host(count, index),
    ),
  );
  return t.state<_HostState>(find.byType(_Host));
}

class _Host extends StatefulWidget {
  const _Host(this.count, this.index);
  final int count, index;
  @override
  State<_Host> createState() => _HostState();
}

/// Stands in for the desk around the overview.
class _HostState extends State<_Host> {
  late int index = widget.index;
  bool overview = false;
  late final takes = [for (var i = 0; i < widget.count; i++) _work(i)];
  late final cameras = [
    for (var i = 0; i < widget.count; i++)
      DeskCamera()
        ..zoom = 1 + i * .15
        ..pan = Offset(34.0 - i * 20, -21),
  ];

  static NetworkTake _work(int i) {
    final take = NetworkTake()..demonstrate();
    if (i.isOdd) take.connect('Laptop', 'Database');
    take
      ..note(const Offset(40, 150), 'Try a different relay')
      ..draw(const [Offset(-300, -90), Offset(-220, -140), Offset(-150, -80)]);
    return take;
  }

  void wrapUp() => setState(() => overview = true);
  void close(int i) => setState(() {
    index = i;
    overview = false;
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final area = Rect.fromLTWH(0, 0, box.maxWidth * .86, box.maxHeight * .8);
      final scale = cameras[index].scaleIn(area);
      final origin = area.center + cameras[index].pan;
      return RepaintBoundary(
        key: const Key('frame'),
        child: ColoredBox(
          color: mat,
          child: DeskOverview(
            takes: takes,
            labels: [
              'Original route',
              for (var i = 1; i < takes.length; i++) 'My copy $i',
            ],
            index: index,
            cameras: cameras,
            area: area,
            overview: overview,
            open: close,
            path: const [],
            child: CustomPaint(
              key: editorKey,
              size: Size.infinite,
              painter: DeskGrid(origin, scale),
              foregroundPainter: MatArt(
                NetworkView(takes[index]),
                origin,
                scale,
                textScale:
                    (MediaQuery.textScalerOf(context).scale(1) * .84 / scale)
                        .clamp(1.0, 1.4),
              ),
            ),
          ),
        ),
      );
    },
  );
}
