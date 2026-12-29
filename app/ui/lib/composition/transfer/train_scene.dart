import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../study.dart';
import 'frame.dart';
import 'strokes.dart';
import 'train_model.dart';

/// Maps metres from the release point onto a canvas of any size. A narrow
/// canvas shows less of the landscape, so the fall stays readable.
@immutable
class TrainView {
  const TrainView(this.width);
  final double width;

  static const release = Offset(330, 206), metre = 57.8, height = 404.0;

  bool get narrow => width < 560;
  double get _shown => narrow ? 560 : 900;
  double get scale => width / _shown;
  double get left => narrow ? 150 : 0;
  Size get size => Size(width, height * scale);

  Offset toCanvas(Offset metres) =>
      (release + metres * metre - Offset(left, 0)) * scale;
  Offset toMetres(Offset canvas) =>
      (canvas / scale + Offset(left, 0) - release) / metre;
}

typedef PinMark = ({Fall fall, double at});

class TrainPainter extends CustomPainter {
  const TrainPainter({
    required this.fall,
    required this.view,
    required this.at,
    required this.sketch,
    required this.pin,
    required this.earlier,
    required this.dots,
    required this.plumb,
    this.ferry = false,
    this.cameraMix,
  });

  final Fall fall;
  final Viewpoint view;
  final double at;
  final List<Offset> sketch;
  final PinMark? pin;
  final Fall? earlier;
  final bool dots, plumb, ferry;
  final double? cameraMix;
  double get _aboard => cameraMix ?? (view == Viewpoint.train ? 1 : 0);

  static const _floor = 206 + Fall.dropHeight * TrainView.metre + 12;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = TrainView(size.width);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(frame.scale)
      ..translate(-frame.left, 0);
    final travelled = fall.carriage(at) * TrainView.metre;
    final camera = travelled * _aboard;
    if (ferry) {
      _harbour(canvas, camera);
    } else {
      _landscape(canvas, camera);
    }
    canvas
      ..save()
      ..translate(travelled - camera, 0);
    if (ferry) {
      _ferry(canvas);
    } else {
      _carriage(canvas, travelled);
    }
    _speed(canvas);
    canvas.restore();
    // Marks keep their size on screen when the scene is shown small.
    _marks(canvas, travelled - camera, frame.narrow ? 1.45 : 1);
    canvas.restore();
  }

  Offset _ball(Fall fall, double t) =>
      TrainView.release +
      Offset(fall.forward(t) - _aboard * fall.carriage(t), fall.down(t)) *
          TrainView.metre;

  Path _track(Fall fall, double until) =>
      strokePath([for (var i = 0; i <= 28; i++) _ball(fall, until * i / 28)]);

  static final _sky = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xff221d43),
        Color(0xff524583),
        Color(0xffbc7997),
        Color(0xffffc38b),
      ],
      stops: [0, .32, .6, .8],
    ).createShader(const Rect.fromLTWH(0, 0, 900, TrainView.height));

  void _landscape(Canvas canvas, double camera) {
    canvas.drawRect(const Rect.fromLTWH(0, 0, 900, 410), _sky);
    final random = math.Random(8);
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(
        Offset(random.nextDouble() * 900, random.nextDouble() * 110),
        .5 + random.nextDouble() * 1.2,
        Paint()
          ..color = Colors.white.withValues(
            alpha: .25 + random.nextDouble() * .6,
          ),
      );
    }
    canvas
      ..drawCircle(
        const Offset(650, 74),
        58,
        Paint()..color = const Color(0x33ffd9a0),
      )
      ..drawCircle(
        const Offset(650, 74),
        33,
        Paint()..color = const Color(0xffffdfa1),
      );
    void ridge(double pace, double base, double tall, double step, Color c) {
      final path = Path()..moveTo(-60, 340);
      var i = 0;
      for (var x = -60.0; x < 1300; x += step) {
        final rise = tall * (.45 + .55 * math.sin(i * 2.4 + pace * 9).abs());
        path
          ..lineTo(x, base - rise)
          ..lineTo(x + step * .55, base - rise * .3);
        i++;
      }
      path
        ..lineTo(1300, 340)
        ..close();
      canvas
        ..save()
        ..translate(-camera * pace, 0)
        ..drawPath(path, Paint()..color = c)
        ..restore();
    }

    ridge(.12, 235, 120, 150, const Color(0xff81699f));
    ridge(.28, 262, 95, 116, const Color(0xff5a4c84));
    canvas
      ..save()
      ..translate(-camera * .62, 0);
    for (var i = 0; i < 92; i++) {
      final x = i * 14.0 - 40, tall = 40 + random.nextDouble() * 62;
      final foot = 318 + random.nextDouble() * 10;
      canvas.drawPath(
        Path()
          ..moveTo(x, foot - tall)
          ..lineTo(x + tall * .24, foot)
          ..lineTo(x - tall * .24, foot)
          ..close(),
        Paint()
          ..color = const [
            Color(0xff35345b),
            Color(0xff292c51),
            Color(0xff3d3c68),
          ][i % 3],
      );
    }
    canvas
      ..restore()
      ..save()
      ..translate(-camera, 0)
      ..drawRect(
        const Rect.fromLTWH(-20, 312, 1300, 100),
        Paint()..color = const Color(0xff242347),
      );
    // Posts and sleepers stand on the ground, so they show who is moving.
    for (var x = 20.0; x < 1280; x += 86) {
      canvas
        ..drawRect(
          Rect.fromLTWH(x, 292, 6, 72),
          Paint()..color = const Color(0xff1b1a38),
        )
        ..drawRect(
          Rect.fromLTWH(x - 2, 290, 10, 5),
          Paint()..color = const Color(0xffb58aa0),
        );
    }
    canvas.drawRect(
      const Rect.fromLTWH(-20, 372, 1300, 40),
      Paint()..color = const Color(0xff181a37),
    );
    for (var x = 0.0; x < 1280; x += 30) {
      canvas.drawRect(
        Rect.fromLTWH(x, 391, 18, 6),
        Paint()..color = const Color(0xff5a4b6e),
      );
    }
    canvas
      ..drawRect(
        const Rect.fromLTWH(-20, 386, 1300, 4),
        Paint()..color = const Color(0xffc29899),
      )
      ..restore();
  }

  void _carriage(Canvas canvas, double travelled) {
    Paint fill(int color) => Paint()..color = Color(color);
    RRect box(double l, double t, double r, double b, double radius) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));

    final body = Path()
      ..moveTo(-320, 148)
      ..lineTo(566, 148)
      ..cubicTo(604, 148, 616, 176, 634, 214)
      ..lineTo(664, 288)
      ..quadraticBezierTo(676, 316, 672, 346)
      ..lineTo(662, 360)
      ..lineTo(-320, 360)
      ..close();
    canvas
      ..drawRect(const Rect.fromLTRB(-320, 352, 646, 374), fill(0xff14182f))
      ..drawPath(body, fill(0xff2f7f92))
      ..save()
      ..clipPath(body)
      ..drawRect(const Rect.fromLTRB(-320, 148, 700, 164), fill(0xfffcf1d8))
      ..drawRect(const Rect.fromLTRB(-320, 338, 700, 346), fill(0xfff2bc65))
      ..drawRect(const Rect.fromLTRB(-320, 346, 700, 362), fill(0xff1f4a63))
      ..restore();
    for (final x in const [-214.0, -112.0, 0.0, 98.0]) {
      canvas
        ..drawRRect(box(x, 186, x + 74, 268, 12), fill(0xff1c4258))
        ..drawRRect(box(x + 6, 192, x + 68, 262, 8), fill(0xffffcf86));
    }
    canvas
      ..drawRRect(box(598, 196, 640, 262, 10), fill(0xff17334f))
      ..drawCircle(const Offset(650, 316), 9, fill(0xffffedb5));
    // The side is cut away where the ball falls.
    canvas
      ..drawRRect(box(196, 170, 586, _floor + 6, 16), fill(0xff17334f))
      ..drawRRect(box(204, 178, 578, _floor, 10), fill(0xff54466a));
    for (final x in const [226.0, 316.0, 406.0, 496.0]) {
      canvas
        ..drawRRect(box(x, 194, x + 68, 262, 8), fill(0xff3d345c))
        ..drawRRect(box(x + 4, 198, x + 64, 258, 6), fill(0xff8d6a8d))
        ..drawRect(Rect.fromLTRB(x + 4, 236, x + 64, 258), fill(0xff5c4c7c));
    }
    canvas.drawRect(
      const Rect.fromLTRB(204, _floor - 3, 578, _floor + 3),
      fill(0xffe9b478),
    );
    _passenger(canvas);
    for (final x in const [-190.0, -110.0, 130.0, 210.0, 500.0, 580.0]) {
      canvas
        ..save()
        ..translate(x, 368)
        ..rotate(travelled / 20)
        ..drawCircle(Offset.zero, 20, fill(0xff131b36))
        ..drawCircle(Offset.zero, 14, fill(0xff5d6884));
      for (var i = 0; i < 3; i++) {
        canvas
          ..rotate(math.pi / 3)
          ..drawLine(
            const Offset(-13, 0),
            const Offset(13, 0),
            fill(0xff232945)..strokeWidth = 2.4,
          );
      }
      canvas
        ..drawCircle(Offset.zero, 4, fill(0xffecb895))
        ..restore();
    }
    if (fall.braking > 0 && at > 0) {
      canvas
        ..drawCircle(const Offset(178, 318), 20, fill(0x55ff7966))
        ..drawCircle(const Offset(178, 318), 7, fill(0xffff7758));
    }
  }

  void _speed(Canvas canvas) {
    final speed = fall.carriageSpeed(at);
    _label(
      canvas,
      '${speed.toStringAsFixed(1)} m/s',
      const Offset(300, 108),
      18,
      const Color(0xfffff1d2),
    );
    if (speed > .1) {
      final end = 300 + 20 + speed * 16;
      final arrow = Paint()
        ..color = const Color(0xffffedc8)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(const Offset(300, 142), Offset(end, 142), arrow)
        ..drawLine(Offset(end, 142), Offset(end - 7, 136), arrow)
        ..drawLine(Offset(end, 142), Offset(end - 7, 148), arrow);
    }
  }

  // The headland and beacon are shore landmarks. They slide past the deck
  // in the passenger view. The sea stays level for the whole experiment.
  void _harbour(Canvas canvas, double camera) {
    Paint fill(int color) => Paint()..color = Color(color);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 900, 405),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff463d80), Color(0xffc07991), Color(0xffffc887)],
        ).createShader(const Rect.fromLTWH(0, 0, 900, 283)),
    );
    canvas
      ..drawCircle(const Offset(554, 117), 72, fill(0x24ffdda2))
      ..drawCircle(const Offset(554, 117), 48, fill(0xffffe2a8));
    for (final (distance, color) in [(.14, 0xff9a6690), (.32, 0xff615786)]) {
      canvas
        ..save()
        ..translate(-camera * distance, 0);
      final hill = Path()..moveTo(-20, 302);
      for (var x = -20.0; x < 1180; x += 45) {
        hill.lineTo(
          x,
          210 +
              32 * math.sin(x * .012 + distance * 10) +
              13 * math.cos(x * .042) +
              distance * 90,
        );
      }
      canvas
        ..drawPath(
          hill
            ..lineTo(1200, 302)
            ..close(),
          fill(color),
        )
        ..restore();
    }
    canvas
      ..save()
      ..translate(-camera * .5, 0);
    canvas
      ..drawPath(
        Path()
          ..moveTo(620, 294)
          ..lineTo(697, 247)
          ..lineTo(786, 233)
          ..lineTo(845, 260)
          ..lineTo(1000, 294)
          ..close(),
        fill(0xff383965),
      )
      ..drawPath(
        Path()
          ..moveTo(722, 246)
          ..lineTo(731, 134)
          ..lineTo(757, 134)
          ..lineTo(767, 246)
          ..close(),
        fill(0xffffe8be),
      )
      ..drawRect(const Rect.fromLTRB(727, 177, 761, 201), fill(0xffc14b46))
      ..drawCircle(const Offset(744, 117), 37, fill(0x38ffcb72))
      ..drawRect(const Rect.fromLTRB(730, 104, 758, 132), fill(0xff282449))
      ..drawRect(const Rect.fromLTRB(735, 109, 753, 126), fill(0xffffdc7e))
      ..drawRect(const Rect.fromLTRB(720, 129, 768, 136), fill(0xff35315d))
      ..drawPath(
        Path()
          ..moveTo(723, 104)
          ..lineTo(744, 84)
          ..lineTo(765, 104)
          ..close(),
        fill(0xff9b414f),
      )
      ..restore();
    canvas.drawRect(
      const Rect.fromLTWH(0, 282, 900, 125),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff4b9eaa), Color(0xff224974)],
        ).createShader(const Rect.fromLTWH(0, 282, 900, 122)),
    );
    final random = math.Random(9);
    for (var i = 0; i < 145; i++) {
      final x = random.nextDouble() * 1220 - camera;
      final y = 284 + random.nextDouble() * 120;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 5 + random.nextDouble() * 40, 2.5),
          const Radius.circular(2),
        ),
        fill((x - 550).abs() < 70 ? 0x99ffe0a2 : 0x508de3dc),
      );
    }
    for (final point in const [
      Offset(98, 68),
      Offset(161, 98),
      Offset(620, 57),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(point.dx - 15, point.dy)
          ..relativeQuadraticBezierTo(10, -1, 15, 7)
          ..relativeQuadraticBezierTo(6, -8, 15, -7),
        fill(0xff39355c)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  void _ferry(Canvas canvas) {
    Paint fill(int color) => Paint()..color = Color(color);
    void panel(double x, double y, double w, double h, int color) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), fill(color));
    panel(-50, 165, 238, 157, 0xffffe8bd);
    panel(-50, 151, 252, 15, 0xff35416a);
    panel(48, 77, 52, 74, 0xffd35048);
    panel(48, 77, 52, 19, 0xff31305a);
    panel(142, 49, 5, 102, 0xff2b3055);
    canvas.drawPath(
      Path()
        ..moveTo(142, 49)
        ..lineTo(84, 62)
        ..lineTo(142, 77)
        ..close(),
      fill(0xffffab47),
    );
    for (var x = -26.0; x < 166; x += 55) {
      panel(x, 188, 39, 43, 0xff436884);
      panel(x + 4, 192, 31, 32, 0xff83c0c6);
    }
    for (var x = 186.0; x <= 600; x += 54) {
      panel(x, 274, 5, 48, 0xffede0c1);
    }
    panel(186, 273, 438, 6, 0xffffefcb);
    panel(186, 294, 428, 3, 0xffede0c1);
    final hull = Path()
      ..moveTo(-58, _floor)
      ..lineTo(601, _floor)
      ..lineTo(628, 302)
      ..lineTo(698, 302)
      ..lineTo(653, 364)
      ..quadraticBezierTo(635, 382, 595, 382)
      ..lineTo(-18, 382)
      ..close();
    canvas
      ..drawPath(hull, fill(0xff253753))
      ..save()
      ..clipPath(hull);
    panel(-58, 363, 760, 20, 0xffd35d50);
    panel(-58, _floor, 760, 7, 0xffffca70);
    for (var x = 18.0; x < 610; x += 53) {
      canvas
        ..drawCircle(Offset(x, 347), 10, fill(0xfff4e3c8))
        ..drawCircle(Offset(x, 347), 7, fill(0xff65899f));
    }
    canvas.restore();
    for (var i = 0; i < 5; i++) {
      panel(533.0 + i * 19, 383.0 - i * 2, 90 - i * 8.0, 3, 0xffa4ded6);
    }
    _passenger(canvas);
  }

  void _passenger(Canvas canvas) {
    final limb = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 11
      ..style = PaintingStyle.stroke;
    canvas
      ..drawLine(
        const Offset(264, 278),
        const Offset(260, _floor - 6),
        limb..color = const Color(0xff2a2548),
      )
      ..drawLine(const Offset(278, 278), const Offset(282, _floor - 6), limb)
      ..drawRRect(
        RRect.fromLTRBR(253, 216, 289, 286, const Radius.circular(15)),
        Paint()..color = const Color(0xffe8785a),
      )
      ..drawLine(
        const Offset(280, 228),
        const Offset(312, 206),
        limb
          ..color = const Color(0xffd0634b)
          ..strokeWidth = 10,
      )
      ..drawCircle(
        const Offset(316, 204),
        5.5,
        Paint()..color = const Color(0xfff2bd97),
      )
      ..drawCircle(
        const Offset(272, 200),
        14,
        Paint()..color = const Color(0xfff2bd97),
      )
      ..drawArc(
        const Rect.fromLTRB(257, 184, 287, 214),
        math.pi * .86,
        math.pi * 1.02,
        true,
        Paint()..color = const Color(0xff33264c),
      );
  }

  void _marks(Canvas canvas, double floorShift, double weight) {
    Paint line(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width * weight;
    // A dark edge keeps every mark legible over sky, paint and windows.
    void trace(Path path, Color color, double width) => canvas
      ..drawPath(path, line(const Color(0xaa1a1631), width + 3))
      ..drawPath(path, line(color, width));

    if (plumb) {
      final x = TrainView.release.dx + floorShift;
      drawDashes(
        canvas,
        Offset(x, TrainView.release.dy),
        Offset(x, _floor),
        line(Dusk.chalk, 2.4),
      );
      canvas.drawLine(
        Offset(x - 12, _floor),
        Offset(x + 12, _floor),
        line(Dusk.chalk, 5),
      );
    }
    if (earlier case final before? when at > 0) {
      trace(_track(before, before.duration), Dusk.lilac, 1.8);
      canvas.drawCircle(
        _ball(before, before.duration),
        9 * weight,
        line(Dusk.lilac, 2),
      );
      _label(
        canvas,
        'before',
        _ball(before, before.duration) + Offset(-28, 17) * weight,
        14 * weight,
        Dusk.lilac,
      );
    }
    if (sketch.length > 1) {
      trace(
        strokePath([
          for (final p in sketch) TrainView.release + p * TrainView.metre,
        ]),
        Dusk.chalk,
        3.6,
      );
    }
    if (at > 0) trace(_track(fall, at), Dusk.gold, 3.4);
    if (dots) {
      for (var t = 0.0; t <= at + .001; t += .1) {
        canvas
          ..drawCircle(
            _ball(fall, t),
            5.4 * weight,
            Paint()..color = const Color(0xff573956),
          )
          ..drawCircle(
            _ball(fall, t),
            4 * weight,
            Paint()..color = const Color(0xfffff0b8),
          );
      }
    }
    final ball = _ball(fall, at);
    canvas
      ..drawCircle(ball, 21 * weight, Paint()..color = const Color(0x44ffd27b))
      ..drawCircle(ball, 12, Paint()..color = const Color(0xffffb437))
      ..drawCircle(
        ball - const Offset(4, 4),
        3.4,
        Paint()..color = const Color(0xffffffda),
      );
    if (pin case final pin?) {
      final spot = _ball(pin.fall, pin.at);
      final flag = spot + Offset(20, -22) * weight;
      canvas
        ..drawCircle(spot, 17 * weight, line(const Color(0xaa1a1631), 5))
        ..drawCircle(spot, 17 * weight, line(Dusk.chalk, 2.6))
        ..drawLine(
          spot + const Offset(12, -12) * weight,
          flag,
          line(Dusk.chalk, 2.6),
        );
      _label(
        canvas,
        '${pin.at.toStringAsFixed(2)} s',
        flag + Offset(3, -20) * weight,
        15 * weight,
        Dusk.chalk,
      );
    }
  }

  void _label(Canvas canvas, String text, Offset at, double size, Color color) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: Study.reading,
          fontSize: size,
          fontWeight: FontWeight.w700,
          color: color,
          shadows: const [Shadow(color: Dusk.night, blurRadius: 5)],
        ),
      ),
    )..layout();
    painter
      ..paint(canvas, at)
      ..dispose();
  }

  @override
  bool shouldRepaint(TrainPainter old) => true;
}
