import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'library.dart';
import 'library_art.dart';
import 'memory_paper.dart';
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
    Cloth._(Color(0xff5d4a99), _cream),
    Cloth._(Color(0xff2c5f74), _cream),
    Cloth._(Color(0xfff2b872), Color(0xff302139)),
    Cloth._(Color(0xff8d4062), _cream),
    Cloth._(Color(0xffcbbff4), Color(0xff2a1e47)),
    Cloth._(Color(0xff2a665f), _cream),
  ];

  // String.hashCode may differ between platforms.
  static int _mark(String id) =>
      id.codeUnits.fold(7, (sum, unit) => (sum * 31 + unit) & 0xffffff);
}

/// The sources as books lying on a shelf, their titles along the spines. A
/// longer text makes a thicker book. Without sources one place is kept free.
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
          child: ReadingLedge(),
        ),
        if (books.isEmpty)
          const ExcludeSemantics(child: _Gap(58, 22, 46))
        else
          ...books,
        CustomPaint(
          size: const Size.fromHeight(40),
          painter: _ShelfPainter(Study.of(context).dark),
        ),
      ],
    );
  }
}

/// The shelf while its books are on their way.
class WaitingShelf extends StatelessWidget {
  const WaitingShelf({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Loading',
    child: ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: ReadingLedge(searching: true),
          ),
          const _Gap(56, 30, 14),
          const _Gap(76, 12, 40),
          const _Gap(60, 22, 24),
          CustomPaint(
            size: const Size.fromHeight(40),
            painter: _ShelfPainter(Study.of(context).dark),
          ),
        ],
      ),
    ),
  );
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
          painter: _SpinePainter(cloth, out, focused, Study.of(context)),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onOpen,
              onHover: (on) => setState(() => hovered = on),
              onFocusChange: (on) => setState(() => focused = on),
              borderRadius: BorderRadius.circular(9),
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              splashColor: cloth.print.withValues(alpha: .16),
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
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(out ? -10 * loose : 0, 0, 0),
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
  const _SpinePainter(this.cloth, this.out, this.focused, this.study);
  final Cloth cloth;

  /// Whether it is pulled forward a little.
  final bool out, focused;
  final Study study;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final spine = RRect.fromRectAndRadius(rect, const Radius.circular(9));
    final deep = Color.lerp(cloth.face, Colors.black, .34)!;
    final light = Color.lerp(cloth.face, Colors.white, .16)!;
    if (out) {
      canvas.drawRRect(
        spine.inflate(3),
        Paint()
          ..color = study.lavender.withValues(alpha: study.dark ? .5 : .4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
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
      old.out != out ||
      old.focused != focused ||
      old.study.dark != study.dark;
}

/// A place on the shelf where a book will stand: [thick] pixels of it.
class _Gap extends StatelessWidget {
  const _Gap(this.thick, this.left, this.right);
  final double thick, left, right;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Container(
      height: thick,
      margin: EdgeInsets.only(left: left, right: right),
      decoration: BoxDecoration(
        color: s.lavender.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: s.rim, width: 1.4),
      ),
    );
  }
}

class _ShelfPainter extends CustomPainter {
  const _ShelfPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final wood = Color(dark ? 0xff6d5a96 : 0xffb58fb0);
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
