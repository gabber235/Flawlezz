// Settings: the few real ones. Which model and key, voice in and voice out,
// how a right answer is marked, what is logged and shared, and the list of
// what the tutor remembers, which the learner can fix. Each group has its own
// colour and drawn mark, and its controls take that colour; voice is green
// because green means voice. Two columns when there is room.
import 'package:flutter/widgets.dart';

import '../lesson_concepts/look.dart';
import 'parts.dart';

enum SettingsView { all, memory }

const settingsNames = {
  SettingsView.all: 'a The settings',
  SettingsView.memory: 'b Memory, fixing a note',
};

/// What the tutor remembers: the kind of note, and the note.
/// Each kind has its own colour, the same on every note of that kind.
const _notes = [
  ('Fact', 'Exam on 22 January', 0),
  ('Fact', 'Studies computer networks', 0),
  ('Knows', 'Routers keep state per sender', 3),
  ('Plan', 'DCTCP next, then datacenter networks', 2),
  ('Teaching', 'Numbers first, the definition after', 1),
  ('Preference', 'Short answers, then a question', 4),
];

class SettingsFrame extends StatelessWidget {
  const SettingsFrame(this.view, {super.key});
  final SettingsView view;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ColoredBox(
      color: look.paper,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final wide = w > h, desk = w >= 1000;
          final fixing = view == SettingsView.memory;
          final settings = _settings(look, desk);
          final memory = _Memory(desk: desk, fixing: fixing);
          final title = Padding(
            padding: EdgeInsets.only(bottom: desk ? 22 : 10),
            child: Text(
              'Settings',
              style: display(desk ? 54 : (wide ? 26 : 34), look.ink, w: 750),
            ),
          );
          if (wide) {
            return Padding(
              padding: desk
                  ? const EdgeInsets.fromLTRB(56, 34, 56, 0)
                  : const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 11,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: settings,
                            ),
                          ),
                        ),
                        SizedBox(width: desk ? 40 : 16),
                        Expanded(
                          flex: 9,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: memory,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          // One column. The second view is the same page, scrolled down to
          // the memory list.
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fixing
                  ? [settings.last, memory]
                  : [title, ...settings, memory],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _settings(Look look, bool desk) => [
    _Group(
      'Model',
      Glyph.key,
      look.topic(5),
      desk: desk,
      children: [
        _Row(
          'Hosted invite',
          'Trial budget: 62% left. Lessons run on a hosted key.',
          desk: desk,
          trailing: InkButton('Use my own key', quiet: true, dense: !desk),
        ),
      ],
    ),
    _Group(
      'Voice',
      Glyph.mic,
      look.voice,
      desk: desk,
      children: [
        _Row(
          'Talk to the tutor',
          'Runs on this device. Off means typing only.',
          desk: desk,
          trailing: _Switch(true, look.voice),
        ),
        _Pick(
          'The tutor speaks aloud',
          const ['When sound matters', 'Always', 'Never'],
          0,
          look.voice,
          desk: desk,
        ),
      ],
    ),
    _Group(
      'A right answer',
      Glyph.spark,
      look.topic(2),
      desk: desk,
      children: [
        _Pick(
          'How the tutor marks it',
          const ['Just say so', 'A small mark', 'A moment'],
          1,
          look.topic(2),
          desk: desk,
        ),
      ],
    ),
    _Group(
      'Logs and sharing',
      Glyph.shelf,
      look.topic(0),
      desk: desk,
      children: [
        _Row(
          'Log my lessons',
          'In detail, to find bad moments and improve the tutor.',
          desk: desk,
          trailing: _Switch(true, look.topic(0)),
        ),
        _Row(
          'Keep my audio',
          'Off unless you turn it on.',
          desk: desk,
          trailing: _Switch(false, look.topic(0)),
        ),
        _Row(
          'Let my visuals improve the shared library',
          'Off still leaves you the whole library.',
          desk: desk,
          trailing: _Switch(true, look.topic(0)),
        ),
      ],
    ),
  ];
}

/// A badge: the group's drawn mark on its colour.
class _Badge extends StatelessWidget {
  const _Badge(this.glyph, this.color, {required this.size});
  final Glyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(size * .32),
      boxShadow: [
        BoxShadow(
          color: Color.lerp(color, const Color(0xFF000000), .35)!,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Center(
      child: GlyphMark(
        glyph,
        color: color.computeLuminance() > .5
            ? const Color(0xFF1F1A3D)
            : const Color(0xFFFFFFFF),
        size: size * .58,
      ),
    ),
  );
}

/// A group of settings: a panel standing on the group's colour, with its
/// badge and name at the top.
class _Group extends StatelessWidget {
  const _Group(
    this.title,
    this.glyph,
    this.color, {
    required this.desk,
    required this.children,
  });
  final String title;
  final Glyph glyph;
  final Color color;
  final bool desk;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final pad = desk ? 18.0 : 14.0;
    return Padding(
      padding: EdgeInsets.only(bottom: desk ? 22 : 16),
      child: DecoratedBox(
        decoration: chunk(
          look,
          edge: color,
          border: color.withValues(alpha: .55),
          radius: desk ? 22 : 18,
          depth: 5,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(pad, pad - 2, pad, desk ? 4 : 2),
              child: Row(
                children: [
                  _Badge(glyph, color, size: desk ? 34 : 28),
                  SizedBox(width: desk ? 12 : 10),
                  Text(title, style: display(desk ? 21 : 17, look.ink)),
                ],
              ),
            ),
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Container(
                  height: 1.5,
                  margin: EdgeInsets.symmetric(horizontal: pad),
                  color: look.line,
                ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: pad,
                  vertical: desk ? 13 : 10,
                ),
                child: child,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One setting: what it is, one plain sentence, and its control.
class _Row extends StatelessWidget {
  const _Row(this.title, this.what, {required this.desk, this.trailing});
  final String title, what;
  final bool desk;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: body(desk ? 16.5 : 14.5, look.ink, w: 650, h: 1.25),
              ),
              Text(what, style: body(desk ? 14.5 : 12.5, look.soft, h: 1.35)),
            ],
          ),
        ),
        if (trailing case final trailing?) ...[
          const SizedBox(width: 12),
          Flexible(flex: 0, child: trailing),
        ],
      ],
    );
  }
}

/// One of a few: the chosen one is a key in the group's colour, pressed
/// down; the others stand up on the page.
class _Pick extends StatelessWidget {
  const _Pick(
    this.title,
    this.options,
    this.chosen,
    this.color, {
    required this.desk,
  });
  final String title;
  final List<String> options;
  final int chosen;
  final Color color;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final onColor = color.computeLuminance() > .45
        ? const Color(0xFF1F1A3D)
        : const Color(0xFFFFFFFF);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: body(desk ? 16.5 : 14.5, look.ink, w: 650, h: 1.25)),
        SizedBox(height: desk ? 10 : 7),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, option) in options.indexed)
              Semantics(
                button: true,
                selected: i == chosen,
                label: option,
                child: Container(
                  margin: EdgeInsets.only(top: i == chosen ? 2 : 0),
                  padding: EdgeInsets.symmetric(
                    horizontal: desk ? 15 : 12,
                    vertical: desk ? 8 : 6,
                  ),
                  decoration: chunk(
                    look,
                    color: i == chosen ? color : look.panel,
                    edge: i == chosen
                        ? Color.lerp(color, const Color(0xFF000000), .35)
                        : look.edge,
                    border: i == chosen ? null : look.line,
                    radius: 999,
                    depth: i == chosen ? 1 : 3,
                  ),
                  child: Text(
                    option,
                    style: body(
                      desk ? 14.5 : 13,
                      i == chosen ? onColor : look.soft,
                      w: i == chosen ? 700 : 550,
                      h: 1.2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// On or off, in the group's colour.
class _Switch extends StatelessWidget {
  const _Switch(this.on, this.color);
  final bool on;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      toggled: on,
      child: Container(
        width: 52,
        height: 30,
        padding: const EdgeInsets.all(3),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: on ? color : look.line,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: on
                    ? Color.lerp(color, const Color(0xFF000000), .35)!
                    : look.faint,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the tutor remembers, as notes the learner can correct, each in the
/// colour of its kind.
class _Memory extends StatelessWidget {
  const _Memory({required this.desk, required this.fixing});
  final bool desk, fixing;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: desk ? 4 : 2),
          child: Row(
            children: [
              _Badge(Glyph.pin, look.topic(1), size: desk ? 34 : 28),
              SizedBox(width: desk ? 12 : 10),
              Flexible(
                child: Text(
                  'What the tutor remembers',
                  style: display(desk ? 21 : 17, look.ink),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: 6, bottom: desk ? 14 : 10),
          child: Text(
            'Fix a note here, or tell the tutor: "my exam moved".',
            style: body(desk ? 14.5 : 12.5, look.soft, h: 1.35),
          ),
        ),
        for (final (i, (kind, note, topic)) in _notes.indexed)
          _Note(kind, note, topic, desk: desk, fixing: fixing && i == 0),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(
    this.kind,
    this.note,
    this.topic, {
    required this.desk,
    required this.fixing,
  });
  final String kind, note;
  final int topic;
  final bool desk, fixing;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final size = desk ? 16.0 : 14.0;
    return Container(
      margin: EdgeInsets.only(bottom: desk ? 10 : 8),
      padding: EdgeInsets.symmetric(
        horizontal: desk ? 14 : 12,
        vertical: desk ? 10 : 8,
      ),
      decoration: chunk(
        look,
        color: fixing ? look.panel : look.tint(topic, .12),
        edge: look.topic(topic),
        border: fixing ? look.ink : look.topic(topic).withValues(alpha: .7),
        borderWidth: fixing ? 2.5 : 1.5,
        radius: 14,
        depth: fixing ? 5 : 3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind,
                      style: body(
                        desk ? 12.5 : 11.5,
                        look.topicInk(topic),
                        w: 750,
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        children: fixing
                            ? [
                                const TextSpan(text: 'Exam on 29 January'),
                                TextSpan(
                                  text: '|',
                                  style: TextStyle(color: look.faint),
                                ),
                              ]
                            : [TextSpan(text: note)],
                      ),
                      style: body(size, look.ink, w: 600, h: 1.25),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (fixing)
                InkButton('Save', dense: true, color: look.topic(topic))
              else ...[
                _Act('Fix', look, desk),
                const SizedBox(width: 12),
                _Act('Forget', look, desk),
              ],
            ],
          ),
          if (fixing)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Was: Exam on 22 January. The plan will be redrawn around '
                'the new date.',
                style: body(desk ? 13.5 : 12, look.soft, h: 1.35),
              ),
            ),
        ],
      ),
    );
  }
}

class _Act extends StatelessWidget {
  const _Act(this.label, this.look, this.desk);
  final String label;
  final Look look;
  final bool desk;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Text(
      label,
      style: body(desk ? 14 : 12.5, look.soft, w: 650, h: 1.2).copyWith(
        decoration: TextDecoration.underline,
        decorationColor: look.faint,
      ),
    ),
  );
}
