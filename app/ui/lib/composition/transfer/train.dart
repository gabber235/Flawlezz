import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../home_palette.dart';
import '../../lesson_key.dart';
import '../../study.dart';
import '../engine.dart';
import 'frame.dart';
import 'strokes.dart';
import 'train_model.dart';
import 'train_scene.dart';

/// A ball dropped in a moving train, seen from the platform or from aboard.
class TrainStudy extends StatefulWidget {
  const TrainStudy({super.key});

  @override
  State<TrainStudy> createState() => _TrainStudyState();
}

class _TrainStudyState extends State<TrainStudy>
    with SingleTickerProviderStateMixin {
  late final _passage = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  bool _ferry = false;
  bool _visited = false;

  void _cross() {
    setState(() {
      _visited = true;
      _ferry = !_ferry;
    });
    final target = _ferry ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _passage.value = target;
    } else {
      _passage.animateTo(target, curve: Curves.easeInOutCubic);
    }
  }

  @override
  void dispose() {
    _passage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final ferry in [false, if (_visited) true])
        AnimatedBuilder(
          animation: _passage,
          child: _DropStudy(ferry: ferry, cross: _cross),
          builder: (_, child) {
            final offset = (ferry ? 1.0 : 0.0) - _passage.value;
            return Offstage(
              offstage: offset.abs() == 1,
              child: TickerMode(
                enabled: ferry == _ferry,
                child: ExcludeFocus(
                  excluding: ferry != _ferry,
                  child: ExcludeSemantics(
                    excluding: ferry != _ferry,
                    child: IgnorePointer(
                      ignoring: offset != 0,
                      child: FractionalTranslation(
                        translation: Offset(offset * .12, 0),
                        child: Opacity(opacity: 1 - offset.abs(), child: child),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
    ],
  );
}

class _DropStudy extends StatefulWidget {
  const _DropStudy({required this.ferry, required this.cross});
  final bool ferry;
  final VoidCallback cross;

  @override
  State<_DropStudy> createState() => _DropStudyState();
}

class _DropStudyState extends State<_DropStudy>
    with SingleTickerProviderStateMixin {
  late final lesson = TrainLesson(ferry: widget.ferry);
  late Fall _setup = lesson.fall;

  /// The playhead belongs to whoever is watching, so moving it edits nothing.
  late final _play = AnimationController(
    vsync: this,
    duration: Duration(microseconds: (_setup.duration * _slowed * 1e6).round()),
  );
  static const _slowed = 3;

  /// Showing the pinned drop instead of today's.
  var _looking = false;

  /// Whether the controls for the train itself are open.
  var _tuning = false;

  @override
  void initState() {
    super.initState();
    lesson.desk.addListener(_changed);
    _play.addListener(_watch);
  }

  /// A new setup starts at release, so its result is still to be found out.
  /// Looking back is the learner's to end, unless the pin itself goes.
  void _changed() {
    if (!lesson.fall.sameSetup(_setup)) {
      _watched.clear();
      _hint = false;
      _dots = false;
      _setup = lesson.fall;
      _play.value = 0;
    }
    if (lesson.pin == null) _looking = false;
  }

  @override
  void dispose() {
    _play.dispose();
    lesson.desk.dispose();
    super.dispose();
  }

  double get _time => _play.value * _setup.duration;

  // Only a completed drop counts as a comparison. Scrubbing back and
  // switching the camera are ways to inspect that same drop.
  final _watched = <Viewpoint>{};
  var _hint = false;
  var _dots = false;
  var _scrubbing = false;
  bool _startedAtEnd = false;
  ({String title, String detail})? _lastPrompt;

  void _watch() {
    if (_play.isCompleted && !_looking && !_scrubbing) {
      _watched.add(lesson.view);
      _hint = false;
    }
  }

  void _changeView(Viewpoint view) {
    if (lesson.desk.session.dragging) return;
    _hint = false;
    lesson.desk.returnToWork();
    lesson.watchFrom(view);
    _watch();
  }

  void _tryBrakes() {
    if (lesson.desk.session.dragging) return;
    lesson.desk.returnToWork();
    lesson.keepTrial();
    lesson.brake(true);
  }

  ({String title, String detail}) _prompt(Viewpoint view, List<Offset> sketch) {
    final outside = view == Viewpoint.platform;
    final vehicle = widget.ferry ? 'ferry' : 'train';
    final place = lesson.place(view);
    if (_looking) {
      return (
        title: 'The moment you pinned from $place',
        detail:
            'Your current experiment is still here. You can try this setup again.',
      );
    }
    if (_hint) {
      return (
        title: lesson.braking
            ? 'Follow the mark on the floor.'
            : 'Watch the gaps between the dots.',
        detail: lesson.braking
            ? 'The brakes slow the train. What horizontal force acts on the ball?'
            : 'Each dot is a tenth of a second later. Compare the gaps across with the gaps down.',
      );
    }
    if (_setup.speed == 0) {
      return (
        title: 'The $vehicle is standing still.',
        detail:
            'Try the drop from both views, then change the speed. Which part of the motion changes?',
      );
    }
    if (!_play.isCompleted) {
      if (_play.value > 0) {
        return (
          title: lesson.braking
              ? 'Watch the ball as the train slows.'
              : 'Follow the ball and the passenger.',
          detail:
              'Move the time slider to compare the ball with the passenger’s hand.',
        );
      }
      if (sketch.length > 1 && lesson.earlierSketch(view)) {
        return (
          title: 'Does your earlier prediction still fit?',
          detail:
              'The mint line is your sketch from another setup. Draw a new one or drop the ball to compare.',
        );
      }
      if (lesson.braking) {
        return (
          title: 'The train brakes. Where will the ball land?',
          detail:
              'The brakes engage at release. Sketch a path relative to the mint mark on the floor.',
        );
      }
      return (
        title: widget.ferry
            ? 'How will the drop look from $place?'
            : 'How will the ball’s path look from $place?',
        detail: sketch.length > 1
            ? 'Your prediction is in mint. Press Drop to compare it with the gold path.'
            : widget.ferry
            ? 'The ferry is cruising steadily. Drag from the ball to predict its path over the deck.'
            : 'A passenger lets go as the train moves. Drag from the ball to sketch your prediction.',
      );
    }
    final landing = _setup.ball(_setup.duration, view);
    final distance = landing.dx.toStringAsFixed(2);
    final prediction = lesson.earlierSketch(view) ? 'earlier sketch' : 'sketch';
    final comparison = sketch.length < 2
        ? null
        : (sketch.last.dx - landing.dx).abs() < .18
        ? 'Your $prediction matches the sideways distance.'
        : sketch.last.dx < landing.dx
        ? 'The ball landed farther right than your $prediction.'
        : 'Your $prediction went farther right than the ball.';
    if (lesson.braking) {
      final ahead = _setup
          .ball(_setup.duration, Viewpoint.train)
          .dx
          .toStringAsFixed(2);
      return (
        title: 'The ball landed $ahead m ahead of the mark.',
        detail:
            '${comparison == null ? '' : '$comparison '}The ball kept moving forward at ${_setup.speed.toStringAsFixed(1)} m/s as the floor slowed.',
      );
    }
    if (_watched.length > 1) {
      return (
        title: widget.ferry
            ? 'You traced one fall from two places.'
            : 'One drop, two different paths.',
        detail: widget.ferry
            ? 'Just like on the train, you and the ball move forward together. From the deck it falls straight down.'
            : 'You and the ball move forward together. What if only the train slows down?',
      );
    }
    return (
      title: outside
          ? 'The ball moved $distance m forward.'
          : 'The ball fell straight down beside you.',
      detail:
          '${comparison == null ? '' : '$comparison '}${outside ? 'What would the passenger see?' : 'What would someone on the ${widget.ferry ? 'shore' : 'platform'} see?'}',
    );
  }

  Widget? _followUp() {
    final landed = _scrubbing ? _startedAtEnd : _play.isCompleted;
    if (_looking || !landed || _setup.speed == 0 || _hint) {
      return null;
    }
    final aboard = lesson.view == Viewpoint.train;
    if (!lesson.braking && _watched.length < 2) {
      return LessonKey(
        label: aboard
            ? (widget.ferry ? 'From shore' : 'From platform')
            : 'Step aboard',
        icon: Icons.swap_horiz_rounded,
        onPressed: () =>
            _changeView(aboard ? Viewpoint.platform : Viewpoint.train),
      );
    }
    if (widget.ferry) return null;
    return LessonKey(
      label: lesson.braking ? 'Try a ferry' : 'Try braking',
      icon: lesson.braking
          ? Icons.directions_boat_outlined
          : Icons.arrow_forward_rounded,
      onPressed: lesson.braking ? widget.cross : _tryBrakes,
    );
  }

  void _drop() {
    if (_play.isAnimating) return setState(_play.stop);
    if (lesson.desk.session.dragging) return;
    lesson.desk.returnToWork();
    lesson.keepTrial();
    if (MediaQuery.disableAnimationsOf(context)) {
      _play.value = _play.value == 1 ? 0 : 1;
      return setState(() {});
    }
    _play
        .forward(from: _play.value == 1 ? 0 : null)
        .whenCompleteOrCancel(() => mounted ? setState(() {}) : null);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([lesson.desk, _play]),
    builder: (context, _) {
      final pin = lesson.pin;
      final seen = _looking ? pin!.fall : lesson.fall;
      final view = _looking ? pin!.view : lesson.view;
      final at = _looking ? pin!.at : _time;
      final sketch = _looking ? pin!.sketch : lesson.sketch(view);
      final prompt =
          (_scrubbing || lesson.desk.session.dragging) && _lastPrompt != null
          ? _lastPrompt!
          : _prompt(view, sketch);
      _lastPrompt = prompt;
      return DeskFrame(
        desk: lesson.desk,
        topic: 'Relative motion',
        opening: prompt.title,
        guidance: Text(prompt.detail),
        resolved:
            !_looking &&
            _play.isCompleted &&
            (lesson.braking || _watched.length > 1),
        next: _followUp(),
        primaryAction: _looking ? null : _tools(context),
        measures: {
          if (!_looking) ...{
            (widget.ferry ? 'Ferry distance' : 'Train distance'): const Ref(
              'ball',
              'stretch',
            ),
            'Ball distance': const Ref('ball', 'landing'),
            'Ahead of the mark': const Ref('ball', 'ahead'),
          },
          if (pin != null) ...{
            'Ball at the pin': const Ref('pin', 'forward'),
            'Pinned ball distance': const Ref('pin', 'landing'),
          },
        },
        // Live gauges keep following today while an older drop is on screen.
        notes: {if (_looking) 'ball': 'today'},
        scene: _Scene(
          lesson: lesson,
          seen: seen,
          view: view,
          at: at,
          sketch: sketch,
          frozen: _looking,
          hint: _dots,
          onSketch: () {
            lesson.desk.returnToWork();
            _play.value = 0;
          },
        ),
        controls: _looking
            ? [_lookBack(context)]
            : [_transport(context), if (_tuning) _setupRow(context)],
        asks: [
          if (!_looking)
            (
              label: _hint
                  ? 'Hide hint'
                  : _dots
                  ? 'Hide time dots'
                  : 'Give me a hint',
              onAsk: () {
                lesson.desk.returnToWork();
                setState(() {
                  _dots = !_dots;
                  _hint = _dots;
                });
              },
            ),
          if (pin != null)
            (label: 'What happens here?', onAsk: lesson.askAboutPin),
          // Trying another setup starts from today's, never from a look back.
          if (!_looking && !widget.ferry)
            (
              label: lesson.braking ? 'Keep it steady' : 'What if it brakes?',
              onAsk: lesson.askAboutBrakes,
            ),
          if (_looking || pin == null)
            (
              label: 'Why does it bend?',
              onAsk: () => lesson.askAboutCurve(pinned: _looking),
            ),
        ],
      );
    },
  );

  Widget _transport(BuildContext context) {
    final study = Study.of(context);
    final (icon, label) = _play.isAnimating
        ? (Icons.pause_rounded, 'Pause')
        : switch (_play.value) {
            0 => (Icons.play_arrow_rounded, 'Drop'),
            1 => (Icons.replay_rounded, 'Replay'),
            _ => (Icons.play_arrow_rounded, 'Play'),
          };
    final play = LessonKey(
      tone: KeyTone.accent,
      icon: icon,
      label: label,
      onPressed: _drop,
    );
    final words = TextStyle(
      color: study.secondary,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    );
    final timeline = Row(
      children: [
        Text('Time', style: words),
        Expanded(
          child: Semantics(
            label: 'Time after release',
            child: Slider(
              activeColor: study.action,
              inactiveColor: study.rim,
              value: _play.value,
              semanticFormatterCallback: (value) =>
                  '${(value * _setup.duration).toStringAsFixed(2)} seconds after release',
              onChangeStart: (_) {
                _startedAtEnd = _play.isCompleted;
                _scrubbing = true;
              },
              onChanged: (value) => _play.value = value,
              onChangeEnd: (_) => setState(() {
                _scrubbing = false;
                _watch();
              }),
            ),
          ),
        ),
        Text(
          '${_time.toStringAsFixed(2)} s',
          style: words.copyWith(
            color: study.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    final viewpoint = DeskSwitch<Viewpoint>(
      options: [
        (
          value: Viewpoint.platform,
          label: widget.ferry ? 'Shore' : 'Platform',
          icon: Icons.location_on_outlined,
        ),
        (
          value: Viewpoint.train,
          label: 'Aboard',
          icon: widget.ferry
              ? Icons.directions_boat_outlined
              : Icons.train_outlined,
        ),
      ],
      selected: lesson.view,
      onChanged: _changeView,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final wide = box.maxWidth >= 768 * scale;
        final together = box.maxWidth >= 330 * scale;
        final transport = Row(
          children: [
            if (together) ...[
              SizedBox(width: wide ? 136 * scale : 108 * scale, child: play),
              SizedBox(width: wide ? 20 : 10),
            ],
            Expanded(child: timeline),
          ],
        );
        if (wide) {
          return Row(
            children: [
              Expanded(child: transport),
              const SizedBox(width: 36),
              Text('Viewpoint', style: words),
              const SizedBox(width: 12),
              SizedBox(width: 260 * scale, child: viewpoint),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!together) play,
            transport,
            const SizedBox(height: 10),
            viewpoint,
          ],
        );
      },
    );
  }

  Widget _tools(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Semantics(
        expanded: _tuning,
        child: TextButton.icon(
          icon: Icon(_tuning ? Icons.expand_less_rounded : Icons.tune_rounded),
          label: Text(widget.ferry ? 'Adjust ferry' : 'Adjust train'),
          onPressed: () => setState(() => _tuning = !_tuning),
        ),
      ),
      if (widget.ferry && !_looking)
        TextButton.icon(
          onPressed: lesson.desk.session.dragging || lesson.desk.busy
              ? null
              : () {
                  _play.stop();
                  widget.cross();
                },
          icon: const Icon(Icons.train_outlined),
          label: const Text('Back to train'),
        ),
      if (lesson.sketch(lesson.view).isNotEmpty)
        TextButton.icon(
          icon: const Icon(Icons.gesture_rounded),
          onPressed: () =>
              lesson.desk.edit({TrainLesson.sketchId(lesson.view): null}),
          label: const Text('Clear sketch'),
        ),
      if (_play.value > 0 && !_play.isAnimating)
        Tooltip(
          message: 'Pin this moment',
          child: TextButton.icon(
            icon: const Icon(Icons.push_pin_outlined),
            label: const Text('Pin moment'),
            onPressed: () => lesson.pinAt(_time),
          ),
        ),
      if (lesson.pin != null)
        Tooltip(
          message: 'Look at the pin',
          child: TextButton.icon(
            icon: const Icon(Icons.history_rounded),
            label: const Text('View pin'),
            onPressed: () => setState(() {
              _play.stop();
              _looking = true;
            }),
          ),
        ),
    ],
  );

  Widget _setupRow(BuildContext context) {
    final study = Study.of(context);
    final desk = lesson.desk;
    final words = TextStyle(fontSize: 16, color: study.ink);
    return Wrap(
      spacing: 18,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Row(
            children: [
              ExcludeSemantics(child: Text('Speed', style: words)),
              Expanded(
                child: Slider(
                  max: TrainLesson.topSpeed,
                  divisions: 16,
                  value: lesson.fall.speed,
                  semanticFormatterCallback: (value) =>
                      'Speed ${value.toStringAsFixed(1)} metres per second',
                  onChangeStart: (_) => desk.beginGesture(),
                  onChanged: (value) {
                    final part = {'train': lesson.speedPart(value)};
                    // Arrow keys change the value without a drag around it.
                    desk.session.dragging
                        ? desk.preview(part)
                        : desk.edit(part);
                  },
                  onChangeEnd: (_) => desk.endGesture(),
                ),
              ),
            ],
          ),
        ),
        if (!widget.ferry)
          MergeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Brake', style: words),
                const SizedBox(width: 8),
                Switch(value: lesson.braking, onChanged: lesson.brake),
              ],
            ),
          ),
      ],
    );
  }

  /// A pinned drop is for looking at. Leaving it is the main thing to do.
  Widget _lookBack(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      LessonKey(
        tone: KeyTone.accent,
        icon: Icons.arrow_back_rounded,
        label: 'Back to today',
        onPressed: () => setState(() => _looking = false),
      ),
      LessonKey(
        icon: Icons.restore_rounded,
        tooltip: 'Use this setup again',
        onPressed: () {
          setState(() => _looking = false);
          lesson.reusePin();
        },
      ),
      LessonKey(
        icon: Icons.delete_outline_rounded,
        tooltip: 'Remove the pin',
        onPressed: () => lesson.desk.edit({'pin': null}),
      ),
    ],
  );
}

class _Scene extends StatefulWidget {
  const _Scene({
    required this.lesson,
    required this.seen,
    required this.view,
    required this.at,
    required this.sketch,
    required this.frozen,
    required this.hint,
    required this.onSketch,
  });

  final TrainLesson lesson;
  final Fall seen;
  final Viewpoint view;
  final double at;
  final List<Offset> sketch;

  /// A past moment is for looking at, not for editing.
  final bool frozen, hint;
  final VoidCallback onSketch;

  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> {
  final _points = <Offset>[];
  var _focused = false;

  TrainLesson get lesson => widget.lesson;
  String get _id => TrainLesson.sketchId(widget.view);

  /// Everything the picture shows, including what sight alone would tell.
  String get _description {
    final spot = widget.seen.ball(widget.at, widget.view);
    String metres(double value) => '${value.toStringAsFixed(2)} metres';
    final earlier = widget.frozen || widget.at == 0 ? null : lesson.earlier;
    return [
      if (widget.frozen) 'Your pinned drop. Today’s experiment is kept.',
      'Seen from ${lesson.place(widget.view)}, the ${lesson.ferry ? 'ferry' : 'train'} moves at '
          '${widget.seen.carriageSpeed(widget.at).toStringAsFixed(1)} metres '
          'per second${widget.seen.braking > 0 ? ' and brakes from release' : ''}.',
      '${widget.at.toStringAsFixed(2)} seconds after release the ball is '
          '${metres(spot.dx)} forward and ${metres(spot.dy)} down.',
      if (earlier != null)
        'An earlier drop at ${earlier.speed.toStringAsFixed(1)} metres per '
            'second, ${earlier.braking > 0 ? 'braking' : 'steady'}, is shown '
            'for comparison.',
      if (lesson.pin case final pin?)
        'A pin marks ${pin.at.toStringAsFixed(2)} seconds.',
      widget.sketch.isEmpty
          ? 'Use the arrow keys to draw your prediction.'
          : 'Your prediction is drawn. Backspace clears it.',
    ].join(' ');
  }

  void _extend(TrainView view, Offset local) {
    final next = view.toMetres(local);
    if (_points.isNotEmpty && (next - _points.last).distance < .04) return;
    _points.add(next);
    lesson.desk.preview({_id: lesson.prediction(_points)});
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (widget.frozen || event is KeyUpEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      lesson.desk.edit({_id: null});
      return KeyEventResult.handled;
    }
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => const Offset(.15, 0),
      LogicalKeyboardKey.arrowLeft => const Offset(-.15, 0),
      LogicalKeyboardKey.arrowDown => const Offset(0, .15),
      LogicalKeyboardKey.arrowUp => const Offset(0, -.15),
      _ => null,
    };
    if (step == null) return KeyEventResult.ignored;
    final drawn = lesson.sketch(widget.view);
    final points = drawn.isEmpty ? [Offset.zero] : drawn;
    widget.onSketch();
    lesson.desk.edit({
      _id: lesson.prediction([...points, points.last + step]),
    });
    return KeyEventResult.handled;
  }

  void _point(TrainView view, Offset local) {
    if (widget.frozen || widget.at == 0) return;
    var best = double.infinity, moment = 0.0;
    for (var i = 1; i <= 60; i++) {
      final t = widget.at * i / 60;
      final spot = view.toCanvas(widget.seen.ball(t, widget.view));
      if ((spot - local).distance < best) {
        best = (spot - local).distance;
        moment = t;
      }
    }
    if (best < 26) lesson.pinAt(moment);
  }

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final desk = lesson.desk;
    return LayoutBuilder(
      builder: (context, box) {
        final view = TrainView(box.maxWidth);
        return Focus(
          onKeyEvent: _key,
          onFocusChange: (focused) => setState(() => _focused = focused),
          child: Semantics(
            label: _description,
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _focused ? study.gold : study.rim,
                  width: _focused ? 3 : 1,
                ),
              ),
              child: RawGestureDetector(
                key: const Key('train scene'),
                gestures: {
                  GrabRecognizer:
                      GestureRecognizerFactoryWithHandlers<GrabRecognizer>(
                        () => GrabRecognizer(grabs: (_) => false),
                        (grab) => grab
                          ..grabs = (local) {
                            final release = view.toCanvas(Offset.zero);
                            return !widget.frozen &&
                                !desk.session.dragging &&
                                (local - release).distance < 34;
                          }
                          ..onStart = (start) {
                            widget.onSketch();
                            _points
                              ..clear()
                              ..add(Offset.zero);
                            desk.beginGesture();
                          }
                          ..onUpdate = (move) {
                            _extend(view, move.localPosition);
                          }
                          ..onEnd = (_) {
                            desk.endGesture(cancel: _points.length < 2);
                          }
                          ..onCancel = () {
                            desk.endGesture(cancel: true);
                          },
                      ),
                  TapGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer
                      >(
                        TapGestureRecognizer.new,
                        (tap) =>
                            tap.onTapUp = (up) =>
                                _point(view, up.localPosition),
                      ),
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: widget.view == Viewpoint.train ? 1 : 0),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 720),
                    curve: Curves.easeInOutCubic,
                    builder: (_, camera, _) => CustomPaint(
                      size: view.size,
                      painter: TrainPainter(
                        cameraMix: camera,
                        fall: widget.seen,
                        view: widget.view,
                        at: widget.at,
                        sketch: widget.sketch,
                        pin: switch (lesson.pin) {
                          final pin? => (fall: pin.fall, at: pin.at),
                          _ => null,
                        },
                        earlier: widget.frozen ? null : lesson.earlier,
                        dots: widget.hint || desk.has('dots'),
                        ferry: lesson.ferry,
                        plumb: widget.seen.braking > 0 || desk.has('plumb'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
