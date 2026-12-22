import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'library.dart';
import 'memory_paper.dart';
import 'observatory.dart';
import 'study.dart';

/// About how long [characters] take to read.
String readingTime(int characters) =>
    'About ${math.max(1, (characters / 1200).round())} min to read';

/// The cloth a source is bound in. It follows from the id, so a book keeps its
/// colour wherever it shows.
@immutable
class Cloth {
  const Cloth._(this.face, this.print);
  factory Cloth.of(String id) => _all[_mark(id) % _all.length];

  final Color face, print;

  static const _cream = Color(0xfffff5e9);
  static const _all = [
    Cloth._(Color(0xff11665c), _cream),
    Cloth._(Color(0xffa8432f), _cream),
    Cloth._(Color(0xffffb544), Color(0xff302139)),
    Cloth._(Color(0xff3d4f8a), _cream),
    Cloth._(Color(0xff7a3f66), _cream),
    Cloth._(Color(0xff8fcabb), Color(0xff16332f)),
  ];

  // String.hashCode may differ between platforms.
  static int _mark(String id) =>
      id.codeUnits.fold(7, (sum, unit) => (sum * 31 + unit) & 0xffffff);
}

/// The sources as books lying on a shelf, their titles along the spines. A
/// longer text makes a thicker book. Without sources the shelf is bare.
class BookPile extends StatelessWidget {
  const BookPile({
    super.key,
    required this.sources,
    required this.onOpen,
    this.leaving,
    this.left,
  });

  final List<SavedSource> sources;
  final ValueChanged<SavedSource>? onOpen;

  /// A deleted book on its way out, and where it lay.
  final ({SavedSource source, int index})? leaving;

  /// Called when [leaving] has gone.
  final VoidCallback? left;

  @override
  Widget build(BuildContext context) {
    Widget book(SavedSource source) => _Book(
      key: ValueKey(source.id),
      source: source,
      onOpen: onOpen == null ? null : () => onOpen!(source),
    );
    final books = [for (final source in sources) book(source)];
    if (leaving case (:final source, :final index)?) {
      books.insert(
        math.min(index, books.length),
        NoteDeparture(
          key: ValueKey('leaving ${source.id}'),
          done: () => left?.call(),
          child: book(source),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: _Nook(),
        ),
        ...books,
        CustomPaint(
          size: const Size.fromHeight(40),
          painter: _ShelfPainter(Study.of(context).dark),
        ),
      ],
    );
  }
}

class _Book extends StatefulWidget {
  const _Book({super.key, required this.source, required this.onOpen});
  final SavedSource source;
  final VoidCallback? onOpen;

  @override
  State<_Book> createState() => _BookState();
}

class _BookState extends State<_Book> {
  bool hovered = false, focused = false;

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final cloth = Cloth.of(source.id);
    final mark = Cloth._mark(source.id);
    final thick = (math.log(math.max(1, source.characters / 600)) / 5).clamp(
      0.0,
      1.0,
    );
    final out = widget.onOpen != null && (hovered || focused);
    return LayoutBuilder(
      builder: (context, box) {
        final loose = box.maxWidth < 420 ? .4 : 1.0;
        final spine = CustomPaint(
          painter: _SpinePainter(cloth, focused, Study.of(context)),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onOpen,
              onHover: (on) => setState(() => hovered = on),
              onFocusChange: (on) => setState(() => focused = on),
              borderRadius: BorderRadius.circular(7),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 40,
                    vertical: 12 + 17 * thick,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        source.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Study.of(
                          context,
                        ).title(20).copyWith(color: cloth.print, height: 1.18),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        readingTime(source.characters),
                        style: TextStyle(color: cloth.print, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        return Padding(
          padding: EdgeInsets.only(
            left: 6 + (mark % 6) * 6 * loose,
            right: 6 + (mark * 5 % 7) * 7 * loose,
          ),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(out ? -6 : 0, 0, 0),
            child: MergeSemantics(
              child: Semantics(
                button: true,
                enabled: widget.onOpen != null,
                child: spine,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SpinePainter extends CustomPainter {
  const _SpinePainter(this.cloth, this.focused, this.study);
  final Cloth cloth;
  final bool focused;
  final Study study;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final spine = RRect.fromRectAndRadius(rect, const Radius.circular(7));
    final deep = Color.lerp(cloth.face, Colors.black, .34)!;
    final light = Color.lerp(cloth.face, Colors.white, .16)!;
    canvas
      ..save()
      ..clipRRect(spine)
      ..drawRect(rect, Paint()..color = cloth.face)
      // The rounded back catches light near its top edge.
      ..drawRect(
        Rect.fromLTWH(0, 3, size.width, 5),
        Paint()..color = light.withValues(alpha: .7),
      )
      ..drawRect(
        Rect.fromLTWH(0, size.height - 6, size.width, 6),
        Paint()..color = deep,
      );
    final foil = Paint()..color = cloth.print.withValues(alpha: .75);
    for (final x in [16.0, size.width - 28]) {
      canvas
        ..drawRect(
          Rect.fromLTWH(x, 0, 12, size.height),
          Paint()..color = deep.withValues(alpha: .55),
        )
        ..drawRect(Rect.fromLTWH(x - 3, 0, 1.6, size.height), foil)
        ..drawRect(Rect.fromLTWH(x + 13.4, 0, 1.6, size.height), foil);
    }
    canvas
      ..restore()
      ..drawRRect(
        spine.deflate(focused ? 1.5 : .6),
        Paint()
          ..color = focused ? study.ink : deep
          ..style = PaintingStyle.stroke
          ..strokeWidth = focused ? 3 : 1.2,
      );
  }

  @override
  bool shouldRepaint(_SpinePainter old) =>
      old.cloth != cloth ||
      old.focused != focused ||
      old.study.dark != study.dark;
}

/// A reading corner: a window, a lamp and the bird. It stands on whatever is
/// below it.
class _Nook extends StatelessWidget {
  const _Nook();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AspectRatio(
            aspectRatio: 320 / 150,
            child: LayoutBuilder(
              builder: (context, box) {
                final unit = box.maxWidth / 320;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _NookPainter(Study.of(context).dark),
                      ),
                    ),
                    Positioned(
                      left: 150 * unit,
                      bottom: -8 * unit,
                      child: FoldedBird(size: 66 * unit),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class _NookPainter extends CustomPainter {
  const _NookPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 320, size.height / 150);
    Color shade(int day, int night) => Color(dark ? night : day);
    Paint fill(Color color) => Paint()..color = color;
    final frame = shade(0xffb5633a, 0xff8a5a63);
    final deep = shade(0xff123e44, 0xff181f42);

    // An arched window with the hills of Home behind it.
    Path arch(double inset) => Path()
      ..moveTo(30 + inset, 126 - inset)
      ..lineTo(30 + inset, 58)
      ..arcToPoint(Offset(136 - inset, 58), radius: Radius.circular(53 - inset))
      ..lineTo(136 - inset, 126 - inset)
      ..close();
    c
      ..drawPath(arch(0), fill(frame))
      ..save()
      ..clipPath(arch(6))
      ..drawRect(
        const Rect.fromLTWH(30, 0, 106, 126),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              shade(0xffffa37b, 0xff292652),
              shade(0xffffdf93, 0xffa56a94),
            ],
          ).createShader(const Rect.fromLTWH(30, 0, 106, 126)),
      )
      ..drawCircle(
        const Offset(98, 56),
        24,
        fill(shade(0x66fff0b4, 0x33ffe8b3)),
      )
      ..drawCircle(
        const Offset(98, 56),
        16,
        fill(shade(0xfffff0b4, 0xffffe8b3)),
      );
    for (final (x, y) in [(52.0, 40.0), (70.0, 24.0), (58.0, 68.0)]) {
      final star = fill(shade(0xccfff5dd, 0xffd9cff2))..strokeWidth = 1.2;
      c
        ..drawLine(Offset(x - 2.4, y), Offset(x + 2.4, y), star)
        ..drawLine(Offset(x, y - 3.2), Offset(x, y + 3.2), star);
    }
    c
      ..drawPath(
        Path()
          ..moveTo(30, 92)
          ..cubicTo(56, 74, 80, 104, 136, 78)
          ..lineTo(136, 126)
          ..lineTo(30, 126)
          ..close(),
        fill(shade(0xff4a9791, 0xff446099)),
      )
      ..drawPath(
        Path()
          ..moveTo(30, 112)
          ..cubicTo(66, 118, 92, 90, 136, 104)
          ..lineTo(136, 126)
          ..lineTo(30, 126)
          ..close(),
        fill(shade(0xff11635d, 0xff263c63)),
      );
    for (final (x, h) in [(46.0, 26.0), (57.0, 18.0), (122.0, 24.0)]) {
      c.drawPath(
        Path()
          ..moveTo(x, 118 - h)
          ..lineTo(x + h * .24, 120)
          ..lineTo(x - h * .24, 120)
          ..close(),
        fill(deep),
      );
    }
    c
      ..restore()
      ..drawRect(const Rect.fromLTWH(81, 8, 4, 116), fill(frame))
      ..drawRect(const Rect.fromLTWH(34, 72, 98, 4), fill(frame))
      ..drawRRect(
        RRect.fromLTRBR(22, 122, 144, 130, const Radius.circular(3)),
        fill(Color.lerp(frame, Colors.white, .18)!),
      );

    // The lamp leans over the bird, and lights it at night.
    if (dark) {
      c.drawPath(
        Path()
          ..moveTo(212, 58)
          ..lineTo(238, 76)
          ..lineTo(228, 150)
          ..lineTo(130, 150)
          ..close(),
        fill(const Color(0x33ffe8b3)),
      );
    }
    final arm = fill(deep)
      ..color = shade(0xff35213b, 0xffcbbdd0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c
      ..drawPath(
        Path()
          ..moveTo(272, 144)
          ..lineTo(286, 92)
          ..lineTo(238, 52),
        arm,
      )
      ..drawCircle(const Offset(286, 92), 5, fill(const Color(0xffffb544)))
      ..drawRRect(
        RRect.fromLTRBR(248, 142, 296, 150, const Radius.circular(4)),
        fill(const Color(0xffc44836)),
      )
      ..save()
      ..translate(230, 56)
      ..rotate(.62)
      ..drawCircle(const Offset(0, 12), 8, fill(const Color(0xffffe8b3)))
      ..drawPath(
        Path()
          ..moveTo(-9, -16)
          ..lineTo(9, -16)
          ..lineTo(24, 13)
          ..lineTo(-24, 13)
          ..close(),
        fill(const Color(0xffe47542)),
      )
      ..drawPath(
        Path()
          ..moveTo(1, -16)
          ..lineTo(9, -16)
          ..lineTo(24, 13)
          ..lineTo(5, 13)
          ..close(),
        fill(const Color(0xffb84942)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_NookPainter old) => old.dark != dark;
}

class _ShelfPainter extends CustomPainter {
  const _ShelfPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final wood = Color(dark ? 0xff7d5560 : 0xffd98f5c);
    final under = Color.lerp(wood, Colors.black, .32)!;
    for (final x in [size.width * .14, size.width * .86]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 7, 14)
          ..lineTo(x + 7, 14)
          ..lineTo(x + 7, 24)
          ..quadraticBezierTo(x + 5, 36, x - 7, 38)
          ..close(),
        Paint()..color = under,
      );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(0, 0, size.width, 18, const Radius.circular(4)),
        Paint()..color = under,
      )
      ..drawRRect(
        RRect.fromLTRBR(0, 0, size.width, 12, const Radius.circular(4)),
        Paint()..color = wood,
      );
    final grain = Paint()
      ..color = under.withValues(alpha: .35)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (final (from, to, y) in [
      (.06, .3, 4.0),
      (.4, .52, 7.5),
      (.63, .93, 5),
    ]) {
      canvas.drawLine(
        Offset(size.width * from, y.toDouble()),
        Offset(size.width * to, y.toDouble()),
        grain,
      );
    }
  }

  @override
  bool shouldRepaint(_ShelfPainter old) => old.dark != dark;
}
