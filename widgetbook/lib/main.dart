// The Widgetbook catalogue: the main screen design directions, and every part
// and both scenes of the visual kit, in night and day, on a phone (sideways
// and upright) and a desktop.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:visual_kit/scenes/projectile.dart';
import 'package:visual_kit/scenes/tcp_slow_start.dart';
import 'package:visual_kit/boards/examples.dart';
import 'package:visual_kit/visual_kit.dart';
import 'package:widgetbook/widgetbook.dart';

import 'main_screen/margin.dart';
import 'main_screen/pinned.dart';
import 'main_screen/spotlight.dart';

void main() => runApp(const KitBook());

const phoneSideways = ViewportData(
  name: 'Phone sideways',
  width: 844,
  height: 390,
  pixelRatio: 3,
  platform: TargetPlatform.iOS,
);
const phoneUpright = ViewportData(
  name: 'Phone upright',
  width: 390,
  height: 844,
  pixelRatio: 3,
  platform: TargetPlatform.iOS,
);
const desktop = ViewportData(
  name: 'Desktop',
  width: 1280,
  height: 800,
  pixelRatio: 1,
  platform: TargetPlatform.linux,
);

class KitBook extends StatelessWidget {
  const KitBook({super.key});

  @override
  Widget build(BuildContext context) => Widgetbook.material(
    addons: [
      ThemeAddon<StagePalette>(
        themes: const [
          WidgetbookTheme(name: 'Dark (night stage)', data: StagePalette.night),
          WidgetbookTheme(
            name: 'Light (daylight stage)',
            data: StagePalette.day,
          ),
        ],
        themeBuilder: (context, palette, child) => StageTheme(
          palette: palette,
          child: ColoredBox(
            color: palette.isNight
                ? const Color(0xFF12112E)
                : const Color(0xFFF6F4FF),
            child: child,
          ),
        ),
      ),
      ViewportAddon([desktop, phoneSideways, phoneUpright]),
    ],
    directories: catalogue(),
  );
}

/// Every use case, by category and component.
List<WidgetbookNode> catalogue() => [
  WidgetbookCategory(
    name: 'Main screen',
    children: [
      for (final (name, screen) in mainScreenDirections)
        WidgetbookComponent(
          name: name,
          useCases: [
            WidgetbookUseCase(name: 'Lesson running', builder: (_) => screen),
          ],
        ),
    ],
  ),
  WidgetbookCategory(
    name: 'Scenes',
    children: [
      WidgetbookComponent(
        name: 'TCP slow start',
        useCases: [
          WidgetbookUseCase(
            name: 'Full screen',
            builder: (_) => _Player(spec: _tcp, scene: tcpSlowStartScene),
          ),
          WidgetbookUseCase(
            name: 'In the chat',
            builder: (_) => _Chat(spec: _tcp, scene: tcpSlowStartScene),
          ),
        ],
      ),
      WidgetbookComponent(
        name: 'Projectile motion',
        useCases: [
          WidgetbookUseCase(
            name: 'Full screen',
            builder: (_) => _Player(spec: _projectile, scene: projectileScene),
          ),
          WidgetbookUseCase(
            name: 'In the chat',
            builder: (_) => _Chat(spec: _projectile, scene: projectileScene),
          ),
        ],
      ),
    ],
  ),
  WidgetbookCategory(
    name: 'Boards',
    children: [
      for (final (name, make) in [
        ('Network (diagram with props)', networkBoard),
        ('Supply and demand (chart)', supplyBoard),
        ('Every prop', propsBoard),
      ])
        WidgetbookComponent(
          name: name,
          useCases: [
            WidgetbookUseCase(
              name: 'Full screen',
              builder: (_) {
                final board = make();
                return _Player(spec: board.spec, scene: board.build);
              },
            ),
            WidgetbookUseCase(
              name: 'In the chat',
              builder: (_) {
                final board = make();
                return _Chat(spec: board.spec, scene: board.build);
              },
            ),
          ],
        ),
    ],
  ),
  WidgetbookCategory(
    name: 'Kit',
    children: [
      WidgetbookComponent(
        name: 'Stage',
        useCases: [
          WidgetbookUseCase(
            name: 'Landscape with hills',
            builder: (_) => const _Player(spec: _still, scene: _landscape),
          ),
          WidgetbookUseCase(
            name: 'Text roles',
            builder: (_) => const _Player(spec: _still, scene: _textRoles),
          ),
          WidgetbookUseCase(
            name: 'Sketch shapes',
            builder: (_) => const _Player(spec: _still, scene: _sketch),
          ),
          WidgetbookUseCase(
            name: 'Ambient life',
            builder: (_) => const _Player(spec: _still, scene: _ambient),
          ),
        ],
      ),
      WidgetbookComponent(
        name: 'Step bar',
        useCases: [
          WidgetbookUseCase(
            name: 'Playing',
            builder: (_) => const _Bar(state: _BarState.playing),
          ),
          WidgetbookUseCase(
            name: 'Paused',
            builder: (_) => const _Bar(state: _BarState.paused),
          ),
          WidgetbookUseCase(
            name: 'Waiting, next glows',
            builder: (_) => const _Bar(state: _BarState.waiting),
          ),
          WidgetbookUseCase(
            name: 'After the last part',
            builder: (_) => const _Bar(state: _BarState.last),
          ),
          WidgetbookUseCase(
            name: 'Dense (phone)',
            builder: (_) => const _Bar(state: _BarState.playing, dense: true),
          ),
        ],
      ),
      WidgetbookComponent(
        name: 'Grabbable',
        useCases: [
          WidgetbookUseCase(
            name: 'Along a line',
            builder: (_) => const _Player(spec: _grabSpec, scene: _grabLine),
          ),
          WidgetbookUseCase(
            name: 'Around a pivot',
            builder: (_) => const _Player(spec: _grabSpec, scene: _grabPolar),
          ),
        ],
      ),
      WidgetbookComponent(
        name: 'Turn sideways prompt',
        useCases: [
          WidgetbookUseCase(
            name: 'Default',
            builder: (_) => const TurnSidewaysPrompt(),
          ),
        ],
      ),
      WidgetbookComponent(
        name: 'Layout check',
        useCases: [
          WidgetbookUseCase(
            name: 'A broken sample and its report',
            builder: (_) => const _Checked(scene: _broken),
          ),
          WidgetbookUseCase(
            name: 'TCP slow start, checked',
            builder: (_) => _Checked(scene: tcpSlowStartScene, spec: _tcp),
          ),
        ],
      ),
    ],
  ),
];

/// The design directions for the main screen: the chat with a lesson running.
const mainScreenDirections = <(String, Widget)>[
  ('A. Margin', MarginScreen()),
  ('B. Pinned stage', PinnedScreen()),
  ('C. Spotlight', SpotlightScreen()),
];

final _tcp = tcpSlowStart;
final _projectile = projectile;
const _still = VisualSpec(title: 'A still stage', big: false);

/// Owns a controller for [spec] for as long as it shows.
class _Owned extends StatefulWidget {
  const _Owned({required this.spec, required this.builder, this.setup});
  final VisualSpec spec;
  final Widget Function(SceneController c) builder;
  final void Function(SceneController c)? setup;

  @override
  State<_Owned> createState() => _OwnedState();
}

class _OwnedState extends State<_Owned> {
  late final SceneController c = SceneController(widget.spec);

  @override
  void initState() {
    super.initState();
    widget.setup?.call(c);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(c);
}

class _Player extends StatelessWidget {
  const _Player({required this.spec, required this.scene});
  final VisualSpec spec;
  final SceneBuilder scene;

  @override
  Widget build(BuildContext context) => _Owned(
    spec: spec,
    builder: (c) => Padding(
      padding: const EdgeInsets.all(12),
      child: VisualPlayer(controller: c, scene: scene),
    ),
  );
}

class _Chat extends StatelessWidget {
  const _Chat({required this.spec, required this.scene});
  final VisualSpec spec;
  final SceneBuilder scene;

  @override
  Widget build(BuildContext context) {
    final p = StagePalette.of(context);
    return _Owned(
      spec: spec,
      builder: (c) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Here is how the window grows, round trip by round trip.',
                  style: StageType.label.copyWith(
                    fontSize: 15,
                    color: p.isNight ? const Color(0xFFE9E7FF) : p.ink,
                  ),
                ),
                const SizedBox(height: 12),
                VisualCard(controller: c, scene: scene),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _BarState { playing, paused, waiting, last }

class _Bar extends StatelessWidget {
  const _Bar({required this.state, this.dense = false});
  final _BarState state;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = StagePalette.of(context);
    return _Owned(
      spec: _tcp,
      setup: (c) {
        c.start();
        switch (state) {
          case _BarState.playing:
            c.seek(3);
            c.advance(1.6);
          case _BarState.paused:
            c.seek(3);
            c.advance(1.6);
            c.playPause();
          case _BarState.waiting:
            c.seek(3);
            c.advance(10);
          case _BarState.last:
            c.seek(9);
            c.advance(10);
        }
      },
      builder: (c) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.skyTop, p.groundBottom],
          ),
        ),
        child: Center(
          child: StepBar(controller: c, dense: dense),
        ),
      ),
    );
  }
}

Widget _landscape(SceneView v) => Stack(
  children: [
    Landscape(
      horizon: v.layout.height * .66,
      moon: Offset(v.layout.width * .8, 110),
      hills: true,
      trees: const [.2, .24, .5, .7, .74, .9],
      grass: true,
      rim: true,
    ),
    SceneText(
      'Night in dark mode, daylight in light mode',
      x: v.layout.width / 2,
      y: 30,
      anchor: Alignment.topCenter,
      role: TextRole.caption,
    ),
  ],
);

Widget _textRoles(SceneView v) {
  final x = v.layout.left + 20;
  return Stack(
    children: [
      Landscape(horizon: v.layout.height * .72),
      SceneText(
        'caption: what happens now',
        x: x,
        y: 40,
        anchor: Alignment.topLeft,
        role: TextRole.caption,
      ),
      SceneText(
        '42',
        x: x,
        y: 110,
        anchor: Alignment.topLeft,
        role: TextRole.big,
      ),
      SceneText(
        'value: 16 m/s',
        x: x,
        y: 170,
        anchor: Alignment.topLeft,
        role: TextRole.value,
      ),
      SceneText(
        'label: segments sent this round',
        x: x,
        y: 210,
        anchor: Alignment.topLeft,
      ),
      SceneText(
        'note: RTT 3',
        x: x,
        y: 250,
        anchor: Alignment.topLeft,
        role: TextRole.note,
      ),
    ],
  );
}

Widget _sketch(SceneView v) {
  final p = v.palette, w = v.layout.width, g = v.layout.height * .7;
  final curve = SketchPath.cubic(
    Offset(w * .15, g - 60),
    Offset(w * .35, g - 260),
    Offset(w * .65, g - 260),
    Offset(w * .85, g - 60),
  );
  return Stack(
    children: [
      Landscape(horizon: g),
      Sketch([
        Shape.oval(Offset(w * .3, g + 6), 60, 9, fill: Fill.solid(p.shade)),
        Shape.box(
          Rect.fromCenter(
            center: Offset(w * .3, g - 40),
            width: 90,
            height: 80,
          ),
          radius: 14,
          fill: Fill.vertical(p.indigo, p.indigoDeep),
          shadow: true,
        ),
        Shape.circle(
          Offset(w * .55, g - 50),
          34,
          fill: Fill.vertical(p.goldLight, p.goldDeep),
          glow: 14,
          shadow: true,
        ),
        Shape.path(curve, stroke: p.gold, strokeWidth: 3, glow: 6),
        Shape.path(
          curve.shifted(const Offset(0, 30)),
          stroke: p.lilac,
          strokeWidth: 2,
          dash: const [6, 5],
        ),
        Shape.circle(curve.at(.62), 9, fill: Fill.solid(p.mint), glow: 8),
        Shape.polygon(
          [Offset(w * .78, g), Offset(w * .84, g - 70), Offset(w * .9, g)],
          fill: Fill.vertical(p.coral, p.coralInk),
          shadow: true,
        ),
      ]),
      SceneText(
        'shapes, paths, glow and shadow',
        x: w / 2,
        y: 30,
        anchor: Alignment.topCenter,
        role: TextRole.caption,
      ),
    ],
  );
}

Widget _ambient(SceneView v) {
  final p = v.palette, w = v.layout.width, g = v.layout.height * .7;
  return Stack(
    children: [
      Landscape(horizon: g, moon: Offset(w * .82, 100)),
      Place(
        x: w * .35,
        y: g - 70,
        child: Spin(
          turnsPerSecond: .25,
          child: SizedBox.square(
            dimension: 90,
            child: CustomPaint(painter: _FanPainter(p.gold, p.goldDeep)),
          ),
        ),
      ),
      Place(
        x: w * .62,
        y: g - 60,
        child: Bob(
          child: Container(
            width: 70,
            height: 50,
            decoration: BoxDecoration(
              color: p.mint,
              borderRadius: BorderRadius.circular(25),
            ),
          ),
        ),
      ),
      SceneText(
        'a spinning motor, a bobbing buoy, twinkling stars',
        x: w / 2,
        y: 30,
        anchor: Alignment.topCenter,
        role: TextRole.caption,
      ),
    ],
  );
}

class _FanPainter extends CustomPainter {
  _FanPainter(this.a, this.b);
  final Color a, b;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 2.094);
      canvas.drawOval(
        Rect.fromLTWH(-9, -size.height / 2, 18, size.height / 2),
        Paint()..color = i.isEven ? a : b,
      );
      canvas.restore();
    }
    canvas.drawCircle(c, 10, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_FanPainter old) => false;
}

const _grabSpec = VisualSpec(
  title: 'grab',
  big: false,
  inputs: [
    InputSpec('level', min: 0, max: 100, initial: 40, step: 1),
    InputSpec('angle', min: 5, max: 85, initial: 35, step: 1),
    InputSpec('power', min: 1, max: 10, initial: 6, step: .5),
  ],
);

Widget _grabLine(SceneView v) {
  final p = v.palette,
      w = v.layout.width,
      top = 120.0,
      bottom = v.layout.contentBottom - 60;
  final level = v.input('level');
  final y = bottom - (bottom - top) * level / 100;
  return Stack(
    children: [
      Landscape(horizon: v.layout.height * .74),
      Sketch([
        Shape.box(
          Rect.fromLTRB(w * .4, y, w * .6, bottom),
          radius: 12,
          fill: Fill.vertical(p.indigo, p.indigoDeep),
          shadow: true,
        ),
        Shape.line(
          Offset(w * .3, y),
          Offset(w * .7, y),
          stroke: p.coral,
          strokeWidth: 2.5,
          dash: const [8, 7],
        ),
      ]),
      SceneText(
        'level ${level.round()}',
        x: w * .5,
        y: y - 10,
        anchor: Alignment.bottomCenter,
        role: TextRole.value,
      ),
      Grabbable(
        id: 'level',
        rule: GrabRule.line(
          input: 'level',
          from: Offset(w * .74, bottom),
          to: Offset(w * .74, top),
        ),
        x: w * .74,
        y: y,
        hint: 'drag up or down',
        ring: p.coral,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(color: p.coral, shape: BoxShape.circle),
        ),
      ),
    ],
  );
}

Widget _grabPolar(SceneView v) {
  final p = v.palette,
      g = v.layout.height * .7,
      pivot = Offset(v.layout.left + 80, g);
  final a = v.input('angle') * math.pi / 180, r = v.input('power') * 30;
  final tip = pivot + Offset(r * math.cos(a), -r * math.sin(a));
  return Stack(
    children: [
      Landscape(horizon: g, hills: true),
      Sketch([
        Shape.line(pivot, tip, stroke: p.gold, strokeWidth: 4, glow: 4),
        Shape.circle(pivot, 14, fill: Fill.solid(p.body), shadow: true),
      ]),
      SceneText(
        '${v.input('angle').round()}° at ${v.input('power')}',
        x: tip.dx + 20,
        y: tip.dy - 20,
        anchor: Alignment.bottomLeft,
        role: TextRole.value,
        color: p.goldInk,
      ),
      Grabbable(
        id: 'aim',
        rule: GrabRule.polar(
          input: 'angle',
          radiusInput: 'power',
          pivot: pivot,
          unitsPerValue: 30,
          magnets: const [45],
        ),
        x: tip.dx,
        y: tip.dy,
        hint: 'drag the arrow',
        hintOffset: const Offset(0, 30),
        hintAnchor: Alignment.topCenter,
        child: const SizedBox.square(dimension: 24),
      ),
    ],
  );
}

/// Deliberately broken: text off the stage, overlapping labels, a hidden
/// label and dim text.
Widget _broken(SceneView v) => Stack(
  children: [
    Landscape(horizon: v.layout.height * .7),
    SceneText(
      'this caption runs off the right edge of the stage',
      x: v.layout.width - 260,
      y: 40,
      anchor: Alignment.topLeft,
      role: TextRole.caption,
    ),
    const SceneText('first label', x: 200, y: 200),
    const SceneText('second label', x: 214, y: 205),
    const SceneText('hidden label', x: 420, y: 220),
    Sketch([
      Shape.box(
        Rect.fromCenter(center: const Offset(420, 220), width: 160, height: 46),
        radius: 10,
        fill: Fill.solid(v.palette.indigoDeep),
      ),
    ]),
    SceneText(
      'dim label',
      x: 300,
      y: 320,
      color: v.palette.skyBottom.withValues(alpha: .9),
    ),
  ],
);

/// Shows [scene] with the layout check's report under it.
class _Checked extends StatefulWidget {
  const _Checked({required this.scene, this.spec = _still});
  final SceneBuilder scene;
  final VisualSpec spec;

  @override
  State<_Checked> createState() => _CheckedState();
}

class _CheckedState extends State<_Checked> {
  final _key = GlobalKey();
  String _report = 'Checking...';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final box = _key.currentContext?.findRenderObject();
      if (box is! RenderBox || !mounted) return;
      final r = await checkLayout(box);
      if (mounted) setState(() => _report = '$r');
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = StagePalette.of(context);
    return _Owned(
      spec: widget.spec,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Expanded(
              child: SceneClock(
                controller: c,
                child: RepaintBoundary(
                  key: _key,
                  child: Stage(controller: c, scene: widget.scene),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
              child: SingleChildScrollView(
                child: Text(
                  _report,
                  style: StageType.label.copyWith(
                    color: p.isNight ? const Color(0xFFE9E7FF) : p.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
