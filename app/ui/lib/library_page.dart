import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'study.dart';

/// The open page of a book bound in [cover], with the pages under it showing
/// at its edges and a ribbon to mark the place.
class OpenPage extends StatelessWidget {
  const OpenPage({super.key, required this.cover, required this.child});
  final Color cover;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => CustomPaint(
      painter: _PagePainter(Study.of(context), cover),
      child: Padding(
        padding: box.maxWidth < 480
            ? const EdgeInsets.fromLTRB(26, 34, 32, 40)
            : const EdgeInsets.fromLTRB(52, 44, 60, 56),
        child: child,
      ),
    ),
  );
}

class _PagePainter extends CustomPainter {
  const _PagePainter(this.study, this.cover);
  final Study study;
  final Color cover;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final edge = Color.lerp(study.panel, study.lavender, .32)!;
    canvas
      // It lies a little above the sky.
      ..drawRRect(
        RRect.fromLTRBR(4, 14, w - 4, h + 8, const Radius.circular(16)),
        Paint()
          ..color = Color(study.dark ? 0x66120c22 : 0x2e3a2644)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      )
      ..drawRRect(
        RRect.fromLTRBR(0, 6, w, h, const Radius.circular(12)),
        Paint()..color = Color.lerp(cover, Colors.black, .3)!,
      )
      ..drawRRect(
        RRect.fromLTRBR(0, 4, w, h - 4, const Radius.circular(12)),
        Paint()..color = cover,
      );
    // The pages below are cut a little wider than the one on top.
    for (var under = 3; under >= 0; under--) {
      final page = RRect.fromLTRBAndCorners(
        8,
        0,
        w - 17 + under * 3,
        h - 21 + under * 3,
        topRight: const Radius.circular(9),
        bottomRight: const Radius.circular(9),
        topLeft: const Radius.circular(3),
        bottomLeft: const Radius.circular(3),
      );
      canvas
        ..drawRRect(page, Paint()..color = study.panel)
        ..drawRRect(
          page,
          Paint()
            ..color = edge
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
    }
    // It ends above the first line of the page.
    final ribbon = w < 480 ? 28.0 : 38.0;
    final gutter = Rect.fromLTWH(8, 0, 24, h - 21);
    canvas
      ..drawRect(
        gutter,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.black.withValues(alpha: study.dark ? .3 : .12),
              Colors.black.withValues(alpha: 0),
            ],
          ).createShader(gutter),
      )
      ..drawPath(
        Path()
          ..moveTo(w - 39, 0)
          ..lineTo(w - 26, 0)
          ..lineTo(w - 26, ribbon)
          ..lineTo(w - 32.5, ribbon - 7)
          ..lineTo(w - 39, ribbon)
          ..close(),
        Paint()..color = study.gold,
      );
  }

  @override
  bool shouldRepaint(_PagePainter old) =>
      old.study.dark != study.dark || old.cover != cover;
}

/// A source exactly as saved, for the learner to read and select. Markdown
/// headings stand out. Their marks take no room and can't be seen, but are still
/// there, so a copy matches the original.
class SourceText extends StatelessWidget {
  const SourceText(this.text, {super.key});
  final String text;

  static final _heading = RegExp(r'^ {0,3}(#{1,6}) +\S');
  static final _fence = RegExp(r'^ {0,3}(```|~~~)');

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final spans = <TextSpan>[];
    final body = StringBuffer();
    void flush() {
      if (body.isEmpty) return;
      spans.add(TextSpan(text: body.toString()));
      body.clear();
    }

    final lines = text.split('\n');
    var code = false;
    for (final (index, line) in lines.indexed) {
      final end = index == lines.length - 1 ? '' : '\n';
      if (_fence.hasMatch(line)) code = !code;
      final level = code ? null : _heading.firstMatch(line)?.group(1)!.length;
      if (level == null) {
        body.write('$line$end');
        continue;
      }
      flush();
      final mark =
          line.length -
          line.substring(line.indexOf('#') + level).trimLeft().length;
      spans.add(
        TextSpan(
          children: [
            TextSpan(
              text: line.substring(0, mark),
              semanticsLabel: '',
              style: const TextStyle(
                color: Colors.transparent,
                fontSize: .01,
                letterSpacing: 0,
              ),
            ),
            TextSpan(text: '${line.substring(mark)}$end'),
          ],
          style: s
              .title(switch (level) {
                1 => 27,
                2 => 23,
                _ => 20,
              })
              .copyWith(height: 1.3),
        ),
      );
    }
    flush();
    return SelectableText.rich(
      TextSpan(children: spans),
      style: TextStyle(color: s.ink, fontSize: 18, height: 1.55),
    );
  }
}
