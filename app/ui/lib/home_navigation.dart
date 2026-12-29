import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'connection.dart';
import 'home_palette.dart';
import 'observatory.dart';
import 'study.dart';
import 'text_size.dart';

/// Both menus stay anchored to their labels. Only choosing a different
/// connection asks to leave the current conversation.
class HomeNavigation extends StatefulWidget {
  const HomeNavigation({
    super.key,
    required this.payment,
    required this.width,
    required this.history,
    required this.library,
    required this.memory,
    required this.manage,
    required this.balance,
    required this.options,
    required this.switchTo,
  });

  final double width;
  final String payment;
  final VoidCallback? history, library, memory, manage;
  final Future<Trial?> Function()? balance;
  final Map<String, String> options;
  final ValueChanged<String>? switchTo;

  @override
  State<HomeNavigation> createState() => _HomeNavigationState();
}

class _HomeNavigationState extends State<HomeNavigation> {
  // Reopening shows this amount while a new read checks it.
  Trial? known;

  // The read may finish after the menu has closed or the payer has changed.
  void _learn(Trial? trial) {
    if (mounted && widget.balance != null) setState(() => known = trial);
  }

  @override
  void didUpdateWidget(HomeNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.balance == null) known = null;
  }

  @override
  Widget build(BuildContext context) {
    final HomeNavigation(
      :width,
      :payment,
      :history,
      :library,
      :memory,
      :manage,
      :balance,
      :options,
      :switchTo,
    ) = widget;
    final s = Study.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final full = width > 530 * scale;
    return Row(
      children: [
        if (width > 440 * scale)
          const Wordmark()
        else
          const FoldedBird(size: 32),
        if (full)
          Container(
            width: 1,
            height: 19,
            color: s.rim,
            margin: const EdgeInsets.only(left: 16, right: 6),
          )
        else
          const SizedBox(width: 4),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _Menu(
              name: 'Connections',
              label: payment,
              enabled: manage != null,
              items: [
                if (balance case final load?)
                  _Allowance(load: load, known: known, learned: _learn)
                else
                  _Heading(caption: 'This chat uses', title: payment),
                if (options.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                    child: Text('Switch to', style: _small(s)),
                  ),
                  for (final option in options.entries)
                    _Entry(
                      title: option.value,
                      icon: Icons.swap_horiz_rounded,
                      onTap: switchTo == null
                          ? null
                          : () => switchTo(option.key),
                    ),
                  const SizedBox(height: 6),
                ],
                _Entry(
                  title: 'Manage connections',
                  icon: Icons.tune_rounded,
                  onTap: manage,
                ),
              ],
            ),
          ),
        ),
        // Looking back is always possible, but the conversation comes first.
        _Menu(
          name: 'Notebook',
          icon: Icons.auto_stories_outlined,
          width: 176,
          enabled: library != null || history != null || memory != null,
          items: [
            _Entry(
              title: 'Library',
              icon: Icons.local_library_outlined,
              onTap: library,
            ),
            _Entry(
              title: 'History',
              icon: Icons.history_rounded,
              onTap: history,
            ),
            _Entry(
              title: 'Memory',
              icon: Icons.lightbulb_outline_rounded,
              onTap: memory,
            ),
            if (TextSize.maybeOf(context) case final size?) _Sizes(size),
          ],
        ),
      ],
    );
  }
}

/// A labelled menu opens from the start of the bar, an [icon] from its end.
class _Menu extends StatefulWidget {
  const _Menu({
    required this.name,
    required this.items,
    this.label,
    this.icon,
    this.width = 288,
    this.enabled = true,
  }) : assert((label == null) != (icon == null));
  final String name;
  final String? label;
  final IconData? icon;
  final double width;
  final List<Widget> items;
  final bool enabled;
  bool get end => icon != null;
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  final focus = FocusNode();
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final screen = MediaQuery.sizeOf(context).width;
    final width = math.min(widget.width, screen - 28);
    // In the compact header align with the bird when there isn't space
    // under the connection label for the full menu.
    final offset = widget.end ? -width : math.min(0.0, screen - 64 - width);
    return MenuAnchor(
      childFocusNode: focus,
      crossAxisUnconstrained: false,
      animated: !still,
      clipBehavior: Clip.antiAlias,
      alignmentOffset: Offset(offset, 6),
      semanticLabel: widget.name,
      style: MenuStyle(
        alignment: widget.end
            ? AlignmentDirectional.bottomEnd
            : AlignmentDirectional.bottomStart,
        visualDensity: VisualDensity.standard,
        fixedSize: WidgetStatePropertyAll(Size.fromWidth(width)),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: s.rim),
          ),
        ),
        backgroundColor: WidgetStatePropertyAll(s.panel),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(7),
        shadowColor: WidgetStatePropertyAll(
          s.dark ? const Color(0x70201536) : const Color(0x373a2644),
        ),
      ),
      menuChildren: widget.items,
      builder: (context, controller, _) {
        final open = controller.isOpen;
        final button = TextButton(
          key: ValueKey(widget.name),
          focusNode: focus,
          style: TextButton.styleFrom(
            foregroundColor: open ? s.ink : s.secondary,
            overlayColor: s.lavender,
            backgroundColor: open
                ? s.lavender.withValues(alpha: .14)
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 11),
            animationDuration: still
                ? Duration.zero
                : const Duration(milliseconds: 170),
          ),
          onPressed: !widget.enabled
              ? null
              : () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                },
          child: widget.icon != null
              ? Icon(widget.icon, size: 21)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        widget.label!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    AnimatedRotation(
                      turns: open ? .5 : 0,
                      duration: still
                          ? Duration.zero
                          : const Duration(milliseconds: 230),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: s.secondary,
                        size: 18,
                      ),
                    ),
                  ],
                ),
        );
        return Semantics(
          expanded: open,
          label: widget.name,
          // Only the icon needs its name spelled out on hover.
          child: widget.icon == null
              ? button
              : Tooltip(
                  message: widget.name,
                  excludeFromSemantics: true,
                  child: button,
                ),
        );
      },
    );
  }
}

TextStyle _small(Study s) => TextStyle(
  fontFamily: Study.reading,
  color: s.secondary,
  fontSize: 14,
  height: 1.35,
);

class _Entry extends StatelessWidget {
  const _Entry({
    required this.title,
    required this.icon,
    required this.onTap,
    this.close = true,
  });
  final String title;
  final IconData icon;
  final bool close;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return MenuItemButton(
      onPressed: onTap,
      closeOnActivate: close,
      overflowAxis: Axis.vertical,
      style: MenuItemButton.styleFrom(
        visualDensity: VisualDensity.standard,
        foregroundColor: s.ink,
        disabledForegroundColor: s.secondary.withValues(alpha: .6),
        iconColor: s.secondary,
        overlayColor: s.lavender,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: Study.reading,
                fontWeight: FontWeight.w500,
                fontSize: 15.5,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The size of all text. The menu stays open, so sizes can be tried.
class _Sizes extends StatelessWidget {
  const _Sizes(this.size);
  final TextSize size;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    Widget step(String name, IconData icon, VoidCallback? go) => Tooltip(
      message: name,
      child: IconButton(
        onPressed: go,
        icon: Icon(icon, size: 19),
        style: IconButton.styleFrom(
          foregroundColor: s.ink,
          disabledForegroundColor: s.secondary.withValues(alpha: .45),
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: s.rim)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Text('Text size', style: _small(s)),
            ),
            Row(
              children: [
                step(
                  'Make text smaller',
                  Icons.remove_rounded,
                  size.smallest ? null : size.smaller,
                ),
                Expanded(
                  child: Tooltip(
                    message: 'Reset text size to 100%',
                    child: TextButton(
                      onPressed: size.reset,
                      style: TextButton.styleFrom(
                        foregroundColor: s.ink,
                        minimumSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${(size.value * 100).round()}%',
                          style: const TextStyle(
                            fontFamily: Study.reading,
                            fontWeight: FontWeight.w600,
                            fontSize: 15.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                step(
                  'Make text larger',
                  Icons.add_rounded,
                  size.largest ? null : size.larger,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The first thing in the menu sits directly on its surface.
class _Heading extends StatelessWidget {
  const _Heading({this.caption, required this.title, this.detail});
  final String title;
  final String? caption, detail;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (caption case final caption?) ...[
            Text(caption, style: _small(s)),
            const SizedBox(height: 1),
          ],
          Text(title, style: s.title(19)),
          if (detail case final detail?) ...[
            const SizedBox(height: 3),
            Text(detail, style: _small(s)),
          ],
        ],
      ),
    );
  }
}

class _Allowance extends StatefulWidget {
  const _Allowance({
    required this.load,
    required this.known,
    required this.learned,
  });
  final Future<Trial?> Function() load;
  final Trial? known;
  final ValueChanged<Trial?> learned;
  @override
  State<_Allowance> createState() => _AllowanceState();
}

class _AllowanceState extends State<_Allowance> {
  // One read per opening. Incoming tutor tokens must not restart this request.
  late Future<Trial?> request = _read();
  // An amount from before a refill says nothing about the credit left now.
  late final Trial? known = widget.known?.endsAt.isAfter(DateTime.now()) == true
      ? widget.known
      : null;

  Future<Trial?> _read() async {
    final _Allowance(:load, :learned) = widget;
    final trial = await load();
    learned(trial);
    return trial;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Trial?>(
    future: request,
    builder: (context, snapshot) {
      final checking = snapshot.connectionState != ConnectionState.done;
      final trial = checking ? known : snapshot.data;
      if (checking || trial != null) {
        return _Balance(trial: trial, checking: checking);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: snapshot.hasError
                ? const _Heading(
                    title: 'Couldn’t check your balance',
                    detail: 'Check your network and try again.',
                  )
                : const _Heading(
                    title: 'No hosted credit',
                    detail: 'This account has none right now.',
                  ),
          ),
          _Entry(
            title: 'Retry balance check',
            close: false,
            icon: Icons.refresh_rounded,
            onTap: () => setState(() {
              request = _read();
            }),
          ),
        ],
      );
    },
  );
}

/// The amount, with a moon that wanes as credit is used. Before the first
/// read arrives, soft shapes hold exactly the space the words will take.
class _Balance extends StatelessWidget {
  const _Balance({required this.trial, required this.checking});
  final Trial? trial;
  final bool checking;

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final trial = this.trial;
    final remaining = trial == null || !trial.active || trial.budget <= 0
        ? 0.0
        : (trial.budget - trial.spent).clamp(0, trial.budget).toDouble();
    final caption = trial == null
        ? 'Checking balance…'
        : trial.ended || (!trial.weekly && !trial.active)
        ? (trial.weekly ? 'Weekly credit ended' : 'Trial ended')
        : trial.renews
        ? 'Left this week'
        : 'Trial credit left';
    final next = trial == null
        ? 'Refills on a day at a time'
        : trial.renews
        ? trial.refill(context)
        : trial.active && !trial.ended
        ? 'Available until ${MaterialLocalizations.of(context).formatMediumDate(trial.endsAt)}'
        : 'Switch or add a connection to keep studying.';

    Widget hold(Widget words) => trial != null
        ? words
        : ExcludeSemantics(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(opacity: 0, child: words),
                Positioned.fill(
                  child: FractionallySizedBox(
                    heightFactor: .46,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: s.lavender.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caption, style: _small(s)),
                    const SizedBox(height: 2),
                    AnimatedOpacity(
                      // A remembered amount firms up once it is confirmed.
                      opacity: checking && trial != null ? .68 : 1,
                      duration: still
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      child: hold(
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '\$${remaining.toStringAsFixed(2)}',
                                style: s.title(28),
                              ),
                              TextSpan(
                                text:
                                    '  of \$${(trial?.budget ?? 0).toStringAsFixed(2)}',
                                style: _small(s).copyWith(fontSize: 15),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              TweenAnimationBuilder<double>(
                tween: Tween(
                  end: trial == null || trial.budget <= 0
                      ? 0
                      : remaining / trial.budget,
                ),
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (_, lit, _) => CustomPaint(
                  size: const Size.square(44),
                  painter: _MoonPainter(lit, s.dark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          hold(Text(next, style: _small(s))),
        ],
      ),
    );
  }
}

/// The lit area is exactly the remaining share of the disc.
class _MoonPainter extends CustomPainter {
  const _MoonPainter(this.lit, this.dark);
  final double lit;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final disc = Rect.fromCircle(center: center, radius: radius);
    canvas.drawOval(
      disc,
      Paint()..color = dark ? const Color(0xff4b4177) : const Color(0xffe5dbe9),
    );
    if (lit <= 0) return;
    final half = Path()..addArc(disc, -math.pi / 2, math.pi);
    final shadowEdge = Path()
      ..addOval(
        Rect.fromCenter(
          center: center,
          width: radius * 2 * (2 * lit - 1).abs(),
          height: radius * 2,
        ),
      );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-.32);
    canvas.translate(-center.dx, -center.dy);
    final face = Path.combine(
      lit >= .5 ? PathOperation.union : PathOperation.difference,
      half,
      shadowEdge,
    );
    canvas.drawPath(
      face,
      Paint()..color = dark ? const Color(0xffffe3a6) : const Color(0xfff6c465),
    );
    canvas.clipPath(face);
    final crater = Paint()
      ..color = dark ? const Color(0xfff0c884) : const Color(0xffe5a848);
    for (final (x, y, r) in const [
      (.42, -.34, .17),
      (.5, .26, .23),
      (-.2, .1, .13),
      (-.42, -.4, .15),
    ]) {
      canvas.drawCircle(center + Offset(x, y) * radius, r * radius, crater);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.lit != lit || old.dark != dark;
}

enum NotebookArt { books, clock, memory }

/// The illustration that names a Notebook section.
class NotebookIcon extends StatelessWidget {
  const NotebookIcon(this.art, {super.key, required this.active});
  final NotebookArt art;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final dark = Study.of(context).dark;
    Widget draw(double opened, double hover) => CustomPaint(
      size: const Size.square(42),
      painter: _Vignette(art, dark, opened: opened, hover: hover),
    );
    if (MediaQuery.disableAnimationsOf(context)) return draw(1, 0);
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 890),
        curve: Interval(.09 + art.index * .105, .78 + art.index * .105),
        builder: (_, opened, _) => TweenAnimationBuilder<double>(
          tween: Tween(end: active ? 1 : 0),
          duration: Duration(milliseconds: active ? 420 : 310),
          curve: Curves.easeInOutCubic,
          builder: (_, hover, _) => draw(opened, hover),
        ),
      ),
    );
  }
}

/// Tiny paper illustrations for the Notebook sections.
class _Vignette extends CustomPainter {
  const _Vignette(this.kind, this.dark, {this.opened = 1, this.hover = 0});
  final double opened, hover;
  final NotebookArt kind;
  final bool dark;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.width / 44);
    const violet = 0xff9382db,
        lilac = 0xffd6caff,
        paper = 0xffffefcf,
        ink = 0xff504075,
        peach = 0xfff0997a;
    final gold = dark ? 0xffffda8e : 0xffbc712d;
    Paint paint(int color) => Paint()..color = Color(color);
    void rect(double x, double y, double w, double h, double r, int color) =>
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          paint(color),
        );
    void star(double x, double y, double r, int color) {
      c.drawPath(
        Path()
          ..moveTo(x, y - r)
          ..quadraticBezierTo(x, y, x + r * .85, y)
          ..quadraticBezierTo(x, y, x, y + r)
          ..quadraticBezierTo(x, y, x - r * .85, y)
          ..quadraticBezierTo(x, y, x, y - r),
        paint(color),
      );
    }

    double arrive(double start) => Curves.easeOutBack.transform(
      ((opened - start) / (1 - start)).clamp(0, 1),
    );
    final rise = arrive(0);
    final glint = math.sin(hover * math.pi);
    c.translate(0, 5 * (1 - rise) - 2 * hover);
    c.scale(.83 + .17 * rise + .045 * hover);
    switch (kind) {
      case NotebookArt.books:
        c.rotate(-.08);
        void book(double x, double y, double width, int cover) {
          rect(x, y, width, 10, 3, cover);
          rect(x + 3, y + 2, width - 3, 6, 2, paper);
          rect(x + 7, y + 4.5, width - 7, 1, 1, 0xffe6caaa);
        }
        final middle = arrive(.12), top = arrive(.28);
        book(-16, 7, 33, violet);
        book(
          -13 + 6 * (1 - middle) + 2 * hover,
          -3 - 8 * (1 - middle) - hover,
          31,
          peach,
        );
        c.save();
        c.translate(-6 * (1 - top) - hover, -13 * (1 - top) - 4 * hover);
        c.rotate(-.16 - .24 * (1 - top) - .13 * hover);
        book(-15, -13, 28, lilac);
        rect(2, -11, 4, 8, 0, ink);
        c.restore();
        star(17, -14, (4 + 2.6 * glint) * arrive(.48).clamp(0, 1.1), gold);
      case NotebookArt.clock:
        c.drawCircle(const Offset(-1, 1), 17, paint(violet));
        c.drawCircle(const Offset(-1, 0), 15, paint(lilac));
        c.drawCircle(const Offset(-1, 0), 12.5, paint(paper));
        final hand = paint(ink)
          ..strokeWidth = 2.3
          ..strokeCap = StrokeCap.round;
        void tick(double angle, double length) {
          c.drawLine(
            const Offset(-1, 0),
            Offset(-1 + length * math.sin(angle), -length * math.cos(angle)),
            hand,
          );
        }
        final sweep = Curves.easeInOutCubic.transform(opened);
        tick((sweep - 1) * math.pi * 1.63 + hover * math.pi * 1.5, 8.5);
        tick(2.1 + (sweep - 1) * .43 + hover * .38, 6.6);
        c.drawCircle(const Offset(-1, 0), 2, paint(peach));
        star(14, -13, (6 + 2.5 * glint) * arrive(.45).clamp(0, 1.1), gold);
      case NotebookArt.memory:
        c.save();
        c.rotate(-.2 * rise - .18 * hover);
        c.translate(-hover, 0);
        rect(-15, -15, 27, 32, 4, violet);
        c.restore();
        c.rotate(.11 * rise + .11 * hover);
        c.translate(2 * hover, 9 * (1 - arrive(.18)) - hover);
        rect(-10, -16, 26, 32, 4, lilac);
        rect(-10, -16, 26, 28, 4, paper);
        rect(-5, 1, 15, 2, 1, violet);
        rect(-5, 6, 10, 2, 1, violet);
        star(-3, -8, (6 + 2 * glint) * arrive(.38).clamp(0, 1.1), peach);
        star(6, -11, (3 + hover) * arrive(.56).clamp(0, 1.1), violet);
        star(-16, -13, 4, gold);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Vignette old) =>
      old.kind != kind ||
      old.dark != dark ||
      old.opened != opened ||
      old.hover != hover;
}
