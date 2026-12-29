/// What the tutor remembers about the learner, for the learner to read and
/// change.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'home_palette.dart';
import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'memory_art.dart';
import 'memory_ideas.dart';
import 'memory_paper.dart';
import 'notebook_chrome.dart';
import 'observatory.dart';
import 'study.dart';

typedef Note = ({String key, String text});

/// [strength] is the chance, from 0 to 1, that the learner recalls it now.
typedef Idea = ({String name, double strength, DateTime due});

/// The day a stored YYYY-MM-DD names, or null when there is no such day.
DateTime? calendarDay(String date) {
  final day = DateTime.tryParse(date);
  // Dart reads 30 February as 2 March.
  return day != null && storedDay(day) == date ? day : null;
}

String storedDay(DateTime day) => day.toIso8601String().substring(0, 10);

/// Calendar days from [from] to [to], whatever the clock did in between.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

@immutable
class LearnerMemory {
  const LearnerMemory({
    required this.notes,
    required this.ideas,
    required this.helpers,
    this.goal,
    this.examDate,
  });

  final List<Note> notes;

  /// In order of their due date.
  final List<Idea> ideas;
  final String? goal;

  /// As stored: YYYY-MM-DD, though the tutor may have written a day that does
  /// not exist.
  final String? examDate;
  final bool helpers;

  LearnerMemory after(MemoryChange change) => LearnerMemory(
    notes: switch (change) {
      SaveNote(:final key, :final text) => [
        for (final note in notes)
          note.key == key ? (key: key, text: text) : note,
      ],
      DeleteNote(:final key) => [
        for (final note in notes)
          if (note.key != key) note,
      ],
      _ => notes,
    },
    ideas: ideas,
    goal: change is SetGoal ? change.goal : goal,
    examDate: change is SetExamDate ? change.date : examDate,
    helpers: change is SetHelpers ? change.on : helpers,
  );
}

/// One change the learner makes to their memory.
sealed class MemoryChange {
  const MemoryChange();
}

class SaveNote extends MemoryChange {
  const SaveNote(this.key, this.text);
  final String key, text;
}

class DeleteNote extends MemoryChange {
  const DeleteNote(this.key);
  final String key;
}

class SetGoal extends MemoryChange {
  const SetGoal(this.goal);
  final String? goal;
}

class SetExamDate extends MemoryChange {
  const SetExamDate(this.date);

  /// YYYY-MM-DD.
  final String? date;
}

class SetHelpers extends MemoryChange {
  const SetHelpers(this.on);
  final bool on;
}

class MemoryStage extends StatefulWidget {
  const MemoryStage({
    super.key,
    required this.memory,
    required this.back,
    required this.retry,
    required this.change,
    this.error,
    this.now = DateTime.now,
    this.review,
  });

  /// Null while it loads, or when loading failed with [error].
  final LearnerMemory? memory;
  final String? error;
  final VoidCallback back, retry;

  /// Makes a change, and returns what to tell the learner if it failed. On
  /// success [memory] already holds the change.
  final Future<String?> Function(MemoryChange change) change;
  final DateTime Function() now;

  /// Leaves for the tutor with a request to review ideas. The learner can still
  /// change it there.
  final ValueChanged<String>? review;

  @override
  State<MemoryStage> createState() => _MemoryStageState();
}

enum _Part { goal, date, note, delete, helpers }

/// The one part of the page being changed, and its note if it is about one.
/// Editing and confirming happen on the page itself, so nothing with the
/// learner's words stays behind when this screen goes away.
typedef _Panel = ({_Part part, String? note});

class _MemoryStageState extends State<MemoryStage> {
  static const _goalLimit = 300, _noteLimit = 1000, _firstNotes = 24;
  static const _teaching = 'teaching:';

  final messenger = GlobalKey<ScaffoldMessengerState>();
  final open = GlobalKey();
  final draft = TextEditingController();
  _Panel? panel;
  String original = '';
  DateTime? picked;
  String? problem;
  bool saving = false, all = false;
  Note? leaving;

  bool get dirty => switch (panel?.part) {
    _Part.goal || _Part.note => draft.text.trim() != original,
    _Part.date => picked != null && storedDay(picked!) != original,
    _ => false,
  };

  @override
  void didUpdateWidget(MemoryStage old) {
    super.didUpdateWidget(old);
    if (widget.memory == null) {
      _close();
      leaving = null;
    }
  }

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  void _close() {
    panel = null;
    problem = null;
    picked = null;
    original = '';
    draft.clear();
  }

  /// Whether nothing is unsaved. If something is, shows the learner where.
  bool _settled() {
    if (saving) return false;
    if (!dirty) return true;
    setState(() => problem = 'Save this change or discard it first.');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = open.currentContext;
      if (context == null || !context.mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: .3,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 260),
      );
    });
    return false;
  }

  void _back() {
    if (_settled()) widget.back();
  }

  void _open(_Part part, {String? note, String text = ''}) {
    if (!_settled()) return;
    setState(() {
      _close();
      panel = (part: part, note: note);
      original = text.trim();
      draft.text = text;
    });
  }

  void _write(String text, int limit, MemoryChange change, String done) {
    if (!dirty) {
      setState(_close);
    } else if (text.length > limit) {
      setState(
        () =>
            problem = 'Use at most $limit characters. This has ${text.length}.',
      );
    } else {
      _send(change, done);
    }
  }

  Future<void> _send(MemoryChange change, String done) async {
    if (saving) return;
    final before = widget.memory;
    FocusScope.of(context).unfocus();
    setState(() {
      saving = true;
      problem = null;
    });
    final failure = await widget.change(change);
    if (!mounted) return;
    setState(() {
      saving = false;
      if (failure != null) {
        problem = failure;
        return;
      }
      _close();
      if (change is DeleteNote && !MediaQuery.disableAnimationsOf(context)) {
        leaving = before?.notes
            .where((note) => note.key == change.key)
            .firstOrNull;
      }
    });
    if (failure == null) {
      messenger.currentState
        ?..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            width: math.min(420, MediaQuery.sizeOf(context).width - 36),
            content: Text(done),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Study.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Theme(
        data: s.onSky(Theme.of(context)),
        child: ScaffoldMessenger(
          key: messenger,
          child: Scaffold(
            backgroundColor: s.paper,
            // The sky holds still here: this is a page to read and edit.
            body: TutorSky(
              reading: true,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: s.ink, fontSize: 17, height: 1.42),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    final wide = box.maxWidth >= 900 * scale;
                    final inset = box.maxWidth >= 600 ? 40.0 : 18.0;
                    return Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: inset - 10,
                            vertical: 6,
                          ),
                          child: NotebookBar(
                            back: saving ? null : _back,
                            section: 'Memory',
                          ),
                        ),
                        Expanded(
                          // Content fades out under the bar.
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (bounds) => LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: const [Colors.transparent, Colors.black],
                              stops: [0, (16 / bounds.height).clamp(0, 1)],
                            ).createShader(bounds),
                            child: SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(
                                inset,
                                18,
                                inset,
                                72,
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: wide ? 1090 : 640,
                                  ),
                                  child: _page(s, wide, box.maxWidth),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(Study s, bool wide, double width) {
    final memory = widget.memory;
    final heading = Semantics(
      header: true,
      child: Text('What your tutor remembers', style: s.title(wide ? 48 : 34)),
    );
    final about = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Text(
        'Your tutor uses these notes to plan lessons. You can edit or delete them anytime.',
        style: TextStyle(color: s.secondary, fontSize: 18),
      ),
    );
    final art = MemoryConstellation(
      notes: memory?.notes.length ?? 0,
      width: wide ? 280 : 116,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [heading, const SizedBox(height: 12), about],
                ),
              ),
              const SizedBox(width: 32),
              art,
              const SizedBox(width: 24),
            ],
          )
        else ...[
          LayoutBuilder(
            builder: (context, row) {
              // The longest word needs about six times its letter size. The
              // art gives way before that word would break in two.
              final word = MediaQuery.textScalerOf(context).scale(34) * 6;
              if (row.maxWidth - 128 < word) return heading;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: heading),
                  const SizedBox(width: 12),
                  art,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          about,
        ],
        SizedBox(height: wide ? 28 : 24),
        if (memory == null)
          _waiting(s)
        else ...[
          _goal(s, memory),
          SizedBox(height: wide ? 44 : 36),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: _notes(s, memory)),
                const SizedBox(width: 40),
                Expanded(
                  flex: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ideas(s, memory),
                      const SizedBox(height: 32),
                      _helpers(s, memory),
                    ],
                  ),
                ),
              ],
            )
          else ...[
            _notes(s, memory),
            const SizedBox(height: 36),
            _ideas(s, memory),
            const SizedBox(height: 32),
            _helpers(s, memory),
          ],
        ],
      ],
    );
  }

  Widget _waiting(Study s) => Container(
    padding: const EdgeInsets.all(24),
    decoration: memoryPanel(s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.error case final error?) ...[
          _notice(s, error),
          const SizedBox(height: 16),
          LessonKey(
            tone: KeyTone.accent,
            label: 'Try again',
            icon: Icons.refresh_rounded,
            onPressed: widget.retry,
          ),
        ] else
          Semantics(
            liveRegion: true,
            label: 'Loading what your tutor remembers',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const WritingPencil(width: 120),
                const SizedBox(height: 12),
                Text(
                  'Opening the notebook…',
                  style: TextStyle(color: s.secondary),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _notice(Study s, String text) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: s.blush,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    ),
  );

  Widget _heading(Study s, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Semantics(header: true, child: Text(text, style: s.title(25))),
  );

  /// The problem with the open part, above the keys that act on it.
  List<Widget> _actions(Study s, List<Widget> keys) => [
    if (problem case final text?) ...[
      const SizedBox(height: 12),
      _notice(s, text),
    ],
    const SizedBox(height: 14),
    Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: keys,
    ),
  ];

  Widget _cancel([String label = 'Cancel']) => TextButton(
    onPressed: saving ? null : () => setState(_close),
    child: Text(label),
  );

  Widget _editor(
    Study s, {
    required String label,
    required String save,
    required VoidCallback onSave,
    String? help,
  }) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
    final edge = border(s.secondary.withValues(alpha: .5), 1.5);
    return Column(
      key: open,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        TextField(
          controller: draft,
          autofocus: true,
          enabled: !saving,
          minLines: 2,
          maxLines: null,
          enableIMEPersonalizedLearning: false,
          style: TextStyle(color: s.ink, fontSize: 18, height: 1.42),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: TextStyle(color: s.secondary),
            floatingLabelStyle: TextStyle(color: s.lavender),
            helperText: help,
            helperMaxLines: 3,
            helperStyle: TextStyle(color: s.secondary, fontSize: 15),
            filled: true,
            fillColor: s.dark ? s.paper : s.sheet,
            enabledBorder: edge,
            disabledBorder: edge,
            focusedBorder: border(s.lavender, 2),
          ),
        ),
        ..._actions(s, [
          LessonKey(
            tone: KeyTone.accent,
            label: saving ? 'Saving…' : save,
            onPressed: saving ? null : onSave,
          ),
          ValueListenableBuilder(
            valueListenable: draft,
            builder: (_, _, _) => _cancel(dirty ? 'Discard' : 'Cancel'),
          ),
        ]),
      ],
    );
  }

  Widget _goal(Study s, LearnerMemory memory) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final goal = memory.goal;
    final Widget words;
    Widget? change;
    if (panel?.part == _Part.goal) {
      words = _editor(
        s,
        label: 'Your goal',
        save: 'Save goal',
        help: goal == null ? null : 'Leave this empty to remove your goal.',
        onSave: () {
          final text = draft.text.trim();
          _write(
            text,
            _goalLimit,
            SetGoal(text.isEmpty ? null : text),
            text.isEmpty ? 'Goal removed.' : 'Goal saved.',
          );
        },
      );
    } else {
      change = LessonKey(
        icon: Icons.edit_outlined,
        label: goal == null ? 'Add a goal' : 'Change goal',
        onPressed: saving ? null : () => _open(_Part.goal, text: goal ?? ''),
      );
      words = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your goal',
            style: TextStyle(color: s.lavender, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(goal ?? 'No goal yet', style: s.title(28)),
        ],
      );
    }
    final leaf = CalendarLeaf(
      date: memory.examDate,
      today: widget.now(),
      onPressed: saving
          ? null
          : () => _open(_Part.date, text: memory.examDate ?? ''),
    );
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: memoryPanel(s),
      child: LayoutBuilder(
        builder: (context, box) {
          final beside = box.maxWidth >= 420 * scale;
          return Unfolding(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (beside)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            words,
                            if (change != null) ...[
                              const SizedBox(height: 14),
                              change,
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 28),
                      leaf,
                    ],
                  )
                else ...[
                  words,
                  const SizedBox(height: 18),
                  // Side by side while both fit, with larger text below.
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 18,
                    children: [?change, leaf],
                  ),
                ],
                // The calendar opens under the leaf.
                if (panel?.part == _Part.date)
                  Align(
                    alignment: beside
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: _dates(s, memory),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _dates(Study s, LearnerMemory memory) {
    final now = widget.now();
    final today = DateTime(now.year, now.month, now.day);
    final saved = memory.examDate == null
        ? null
        : calendarDay(memory.examDate!);
    final last = DateTime(today.year + 10, 12, 31);
    return Padding(
      key: open,
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: IgnorePointer(
              ignoring: saving,
              child: CalendarDatePicker(
                initialDate: saved,
                currentDate: today,
                firstDate: saved != null && saved.isBefore(today)
                    ? saved
                    : today,
                lastDate: saved != null && saved.isAfter(last) ? saved : last,
                onDateChanged: (day) => setState(() {
                  picked = day;
                  problem = null;
                }),
              ),
            ),
          ),
          ..._actions(s, [
            LessonKey(
              tone: KeyTone.accent,
              label: saving ? 'Saving…' : 'Save exam date',
              onPressed: saving || !dirty
                  ? null
                  : () => _send(
                      SetExamDate(storedDay(picked!)),
                      'Exam date saved.',
                    ),
            ),
            if (memory.examDate != null)
              TextButton(
                onPressed: saving
                    ? null
                    : () =>
                          _send(const SetExamDate(null), 'Exam date removed.'),
                child: const Text('Remove exam date'),
              ),
            _cancel(dirty ? 'Discard' : 'Cancel'),
          ]),
        ],
      ),
    );
  }

  Widget _notes(Study s, LearnerMemory memory) {
    final notes = [...memory.notes, ?leaving]
      ..sort((a, b) => a.key.compareTo(b.key));
    if (notes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(s, 'Notes about you'),
          FoldedNote(
            back: s.lavender,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 14, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No notes yet. Your tutor can remember what you study and how you like to learn.',
                    style: TextStyle(color: s.secondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    final teaching = notes.where((note) => note.key.startsWith(_teaching));
    final about = notes.where((note) => !note.key.startsWith(_teaching));
    var left = all ? notes.length : _firstNotes;
    final sections = <Widget>[];
    for (final (heading, group, back) in [
      ('Notes about you', about, s.gold),
      ('How you want to be taught', teaching, s.lavender),
    ]) {
      final shown = group.take(left).toList();
      left -= shown.length;
      if (shown.isEmpty) continue;
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 22));
      sections.add(_heading(s, heading));
      for (final note in shown) {
        final card = Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: FoldedNote(
            back: back,
            child: Unfolding(child: _note(s, note)),
          ),
        );
        sections.add(
          KeyedSubtree(
            key: ValueKey(note.key),
            child: note == leaving
                ? NoteDeparture(
                    done: () => setState(() => leaving = null),
                    child: card,
                  )
                : card,
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...sections,
        if (!all && notes.length > _firstNotes)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => setState(() => all = true),
              child: Text('Show all ${notes.length} notes'),
            ),
          ),
      ],
    );
  }

  Widget _note(Study s, Note note) {
    final name = note.key.startsWith(_teaching)
        ? note.key.substring(_teaching.length).trim()
        : note.key;
    final title = name.isEmpty
        ? 'Teaching'
        : name.characters.first.toUpperCase() + name.characters.skip(1).string;
    final part = panel?.note == note.key ? panel!.part : null;
    final heading = Text(
      title,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    );
    if (part == _Part.note) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 12, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            const SizedBox(height: 6),
            _editor(
              s,
              label: 'Note',
              save: 'Save note',
              onSave: () {
                final text = draft.text.trim();
                if (text.isEmpty) {
                  setState(
                    () => problem =
                        'Write something here. To remove the note, discard this change and delete it.',
                  );
                  return;
                }
                _write(
                  text,
                  _noteLimit,
                  SaveNote(note.key, text),
                  'Note saved.',
                );
              },
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 10, bottom: part == null ? 0 : 6),
                child: heading,
              ),
            ),
            if (part == null) ...[
              IconButton(
                tooltip: 'Edit $title',
                color: s.lavender,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: saving
                    ? null
                    : () => _open(_Part.note, note: note.key, text: note.text),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete $title',
                color: s.secondary,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: saving
                    ? null
                    : () => _open(_Part.delete, note: note.key),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Text(note.text),
        ),
        if (part == _Part.delete)
          Padding(
            key: open,
            padding: const EdgeInsets.only(top: 14, right: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Delete this note?', style: s.title(21)),
                      const SizedBox(height: 4),
                      Text(
                        'You can’t undo this. Conversations you already had may still mention it.',
                        style: TextStyle(color: s.secondary, fontSize: 16),
                      ),
                    ],
                  ),
                ),
                ..._actions(s, [
                  LessonKey(
                    label: saving ? 'Deleting…' : 'Delete note',
                    icon: Icons.delete_outline_rounded,
                    onPressed: saving
                        ? null
                        : () => _send(DeleteNote(note.key), 'Note deleted.'),
                  ),
                  _cancel('Keep note'),
                ]),
              ],
            ),
          ),
      ],
    );
  }

  Widget _ideas(Study s, LearnerMemory memory) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(s, 'Ideas you’ve practiced'),
      if (memory.ideas.isEmpty)
        const QuietLake()
      else
        IdeaFlock(
          ideas: memory.ideas,
          today: widget.now(),
          review: switch (widget.review) {
            null => null,
            final review => (request) {
              if (_settled()) review(request);
            },
          },
        ),
    ],
  );

  Widget _helpers(Study s, LearnerMemory memory) {
    final here = panel?.part == _Part.helpers;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      decoration: memoryPanel(s),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: s.onAction,
                activeTrackColor: s.action,
                title: Text(
                  'Find relevant notes automatically',
                  style: s.title(21),
                ),
                value: here && saving ? !memory.helpers : memory.helpers,
                onChanged: saving
                    ? null
                    : (on) {
                        if (!_settled()) return;
                        _open(_Part.helpers);
                        _send(
                          SetHelpers(on),
                          on ? 'Finding notes is on.' : 'Finding notes is off.',
                        );
                      },
              ),
            ),
            Text(
              'Your tutor can look for relevant notes each time you send a message. This costs extra when you use your own key. Turn it off to allow only searches by word. With study credit, automatic searches are always on and use credit.',
              style: TextStyle(color: s.secondary, fontSize: 16),
            ),
            if (here && problem != null) ...[
              const SizedBox(height: 12),
              _notice(s, problem!),
            ],
          ],
        ),
      ),
    );
  }
}
