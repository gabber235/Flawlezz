// Settings: the few real ones. Which model and key, voice in and voice out,
// how a right answer is marked, what is logged and shared, and the list of
// what the tutor remembers, which the learner can fix. One calm page; two
// columns when there is room.
import 'package:flutter/widgets.dart';

import '../lesson_concepts/look.dart';
import 'parts.dart';

enum SettingsView { all, memory }

const settingsNames = {
  SettingsView.all: 'a The settings',
  SettingsView.memory: 'b Memory, fixing a note',
};

/// What the tutor remembers: the kind of note, and the note.
const _notes = [
  ('Fact', 'Exam on 22 January'),
  ('Fact', 'Studies computer networks'),
  ('Knows', 'TCP and IP, roughly'),
  ('Plan', 'DCTCP next, then datacenter networks'),
  ('Teaching', 'Numbers first, the definition after'),
  ('Preference', 'Dictates; read odd words by their sound'),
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
            padding: EdgeInsets.only(bottom: desk ? 18 : 8),
            child: Text(
              'Settings',
              style: display(desk ? 38 : (wide ? 22 : 28), look.ink),
            ),
          );
          if (wide) {
            return Padding(
              padding: desk
                  ? const EdgeInsets.fromLTRB(56, 40, 56, 0)
                  : const EdgeInsets.fromLTRB(18, 10, 18, 0),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: settings,
                            ),
                          ),
                        ),
                        SizedBox(width: desk ? 56 : 20),
                        Expanded(
                          flex: 9,
                          child: SingleChildScrollView(child: memory),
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
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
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
      desk: desk,
      children: [
        _Row(
          'Talk to the tutor',
          'Runs on this device. Off means typing only.',
          desk: desk,
          trailing: const _Switch(true),
        ),
        _Pick(
          'The tutor speaks aloud',
          const ['When sound matters', 'Always', 'Never'],
          0,
          desk: desk,
        ),
      ],
    ),
    _Group(
      'A right answer',
      desk: desk,
      children: [
        _Pick(
          'How the tutor marks it',
          const ['Just say so', 'A small mark', 'A moment'],
          0,
          desk: desk,
        ),
      ],
    ),
    _Group(
      'Logs and sharing',
      desk: desk,
      children: [
        _Row(
          'Log my lessons',
          'In detail, to find bad moments and improve the tutor.',
          desk: desk,
          trailing: const _Switch(true),
        ),
        _Row(
          'Keep my audio',
          'Off unless you turn it on.',
          desk: desk,
          trailing: const _Switch(false),
        ),
        _Row(
          'Let my visuals improve the shared library',
          'Off still leaves you the whole library.',
          desk: desk,
          trailing: const _Switch(true),
        ),
      ],
    ),
  ];
}

/// A titled group of settings.
class _Group extends StatelessWidget {
  const _Group(this.title, {required this.desk, required this.children});
  final String title;
  final bool desk;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: desk ? 22 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(left: 4, bottom: desk ? 8 : 5),
            child: Text(
              title,
              style: display(desk ? 19 : 16, look.ink, w: 600),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: look.panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: look.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) Container(height: 1, color: look.line),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: desk ? 18 : 14,
                      vertical: desk ? 13 : 9,
                    ),
                    child: child,
                  ),
                ],
              ],
            ),
          ),
        ],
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
                style: body(desk ? 16.5 : 14.5, look.ink, w: 600, h: 1.25),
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

/// One of a few: the chosen one in ink, the others outlined.
class _Pick extends StatelessWidget {
  const _Pick(this.title, this.options, this.chosen, {required this.desk});
  final String title;
  final List<String> options;
  final int chosen;
  final bool desk;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: body(desk ? 16.5 : 14.5, look.ink, w: 600, h: 1.25)),
        SizedBox(height: desk ? 9 : 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final (i, option) in options.indexed)
              Semantics(
                button: true,
                selected: i == chosen,
                label: option,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: desk ? 14 : 11,
                    vertical: desk ? 7 : 5,
                  ),
                  decoration: BoxDecoration(
                    color: i == chosen ? look.ink : null,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: i == chosen ? look.ink : look.line,
                    ),
                  ),
                  child: Text(
                    option,
                    style: body(
                      desk ? 14.5 : 13,
                      i == chosen ? look.paper : look.soft,
                      w: i == chosen ? 650 : 500,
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

/// On or off. Ink, not green: green means voice.
class _Switch extends StatelessWidget {
  const _Switch(this.on);
  final bool on;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      toggled: on,
      child: Container(
        width: 46,
        height: 28,
        padding: const EdgeInsets.all(3),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: on ? look.ink : null,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? look.ink : look.faint, width: 1.5),
        ),
        child: Container(
          width: 19,
          height: 19,
          decoration: BoxDecoration(
            color: on ? look.paper : look.faint,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// What the tutor remembers, as a list the learner can correct.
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
          padding: EdgeInsets.only(left: 4, bottom: desk ? 4 : 2),
          child: Text(
            'What the tutor remembers',
            style: display(desk ? 19 : 16, look.ink, w: 600),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: desk ? 10 : 6),
          child: Text(
            'Fix a note here, or tell the tutor: "my exam moved".',
            style: body(desk ? 14.5 : 12.5, look.soft, h: 1.35),
          ),
        ),
        for (final (i, (kind, note)) in _notes.indexed)
          _Note(kind, note, desk: desk, fixing: fixing && i == 0),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.kind, this.note, {required this.desk, required this.fixing});
  final String kind, note;
  final bool desk, fixing;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final size = desk ? 16.0 : 14.0;
    return Container(
      margin: EdgeInsets.only(bottom: desk ? 7 : 5),
      padding: EdgeInsets.symmetric(
        horizontal: desk ? 14 : 12,
        vertical: desk ? 10 : 7,
      ),
      decoration: BoxDecoration(
        color: look.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: fixing ? look.ink : look.line,
          width: fixing ? 2 : 1,
        ),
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
                      style: body(desk ? 12.5 : 11.5, look.faint, w: 650),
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
                InkButton('Save', dense: true)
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
      style: body(desk ? 14 : 12.5, look.soft, w: 600, h: 1.2).copyWith(
        decoration: TextDecoration.underline,
        decorationColor: look.line,
      ),
    ),
  );
}
