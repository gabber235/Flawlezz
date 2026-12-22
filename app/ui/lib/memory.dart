/// What the tutor remembers about the learner, for the learner to read and
/// change.
library;

import 'package:material_ui/material_ui.dart';

import 'lesson_ink.dart';
import 'lesson_key.dart';
import 'memory_ideas.dart';
import 'memory_paper.dart';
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
  });

  /// Null while it loads, or when loading failed with [error].
  final LearnerMemory? memory;
  final String? error;
  final VoidCallback back, retry;

  /// Makes a change, and returns what to tell the learner if it failed. On
  /// success [memory] already holds the change.
  final Future<String?> Function(MemoryChange change) change;
  final DateTime Function() now;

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
        ..showSnackBar(SnackBar(content: Text(done)));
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
      child: ScaffoldMessenger(
        key: messenger,
        child: Scaffold(
          backgroundColor: s.paper,
          body: DefaultTextStyle.merge(
            style: TextStyle(color: s.ink, fontSize: 17, height: 1.42),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                  final wide = box.maxWidth >= 900 * scale;
                  final inset = box.maxWidth >= 600 ? 40.0 : 18.0;
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(inset, 10, inset, 48),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: wide ? 1090 : 640,
                        ),
                        child: _page(s, wide, scale),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(Study s, bool wide, double scale) {
    final memory = widget.memory;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: s.ink,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: saving ? null : _back,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Home'),
          ),
        ),
        SizedBox(height: wide ? 22 : 12),
        Semantics(
          header: true,
          child: Text(
            'What your tutor remembers',
            style: s.title(wide ? 44 : 33),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Your tutor uses this to plan and teach. Correct anything that is wrong, or delete it.',
          style: TextStyle(color: s.muted),
        ),
        SizedBox(height: wide ? 30 : 22),
        if (memory == null)
          ..._waiting(s)
        else ...[
          _goal(s, memory, scale),
          SizedBox(height: wide ? 40 : 32),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: _notes(s, memory)),
                const SizedBox(width: 48),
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
            const SizedBox(height: 32),
            _ideas(s, memory),
            const SizedBox(height: 32),
            _helpers(s, memory),
          ],
        ],
      ],
    );
    return column;
  }

  List<Widget> _waiting(Study s) => [
    if (widget.error case final error?) ...[
      _notice(s, error),
      const SizedBox(height: 16),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: LessonKey(
          label: 'Try again',
          tone: KeyTone.accent,
          onPressed: widget.retry,
        ),
      ),
    ] else
      Semantics(
        liveRegion: true,
        label: 'Loading what your tutor remembers',
        child: const Align(
          alignment: AlignmentDirectional.centerStart,
          child: WritingPencil(width: 120),
        ),
      ),
  ];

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
    final edge = border(s.muted.withValues(alpha: .5), 1.5);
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
            labelStyle: TextStyle(color: s.muted),
            floatingLabelStyle: TextStyle(color: s.accent),
            helperText: help,
            helperMaxLines: 3,
            helperStyle: TextStyle(color: s.muted, fontSize: 15),
            filled: true,
            fillColor: s.paper,
            enabledBorder: edge,
            disabledBorder: edge,
            focusedBorder: border(s.accent, 2),
          ),
        ),
        ..._actions(s, [
          LessonKey(
            label: saving ? 'Saving…' : save,
            tone: KeyTone.accent,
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

  Widget _goal(Study s, LearnerMemory memory, double scale) {
    final goal = memory.goal;
    final Widget words;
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
      words = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your goal',
            style: TextStyle(color: s.accent, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(goal ?? 'No goal yet', style: s.title(28)),
          const SizedBox(height: 14),
          LessonKey(
            icon: Icons.edit_outlined,
            label: goal == null ? 'Add a goal' : 'Change goal',
            onPressed: saving
                ? null
                : () => _open(_Part.goal, text: goal ?? ''),
          ),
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
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: s.sheet,
        border: Border.all(color: s.line),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: s.line, offset: const Offset(0, 4))],
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final beside = box.maxWidth >= 420 * scale;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (beside)
                Row(
                  children: [
                    Expanded(child: words),
                    const SizedBox(width: 28),
                    leaf,
                  ],
                )
              else ...[
                words,
                const SizedBox(height: 22),
                Align(alignment: AlignmentDirectional.centerStart, child: leaf),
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
              label: saving ? 'Saving…' : 'Save exam date',
              tone: KeyTone.accent,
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
          const Text(
            'No notes yet. Your tutor adds them while you talk, such as what you study or how you want to be taught.',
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
      ('How you want to be taught', teaching, s.accent),
    ]) {
      final shown = group.take(left).toList();
      left -= shown.length;
      if (shown.isEmpty) continue;
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 22));
      sections.add(_heading(s, heading));
      for (final note in shown) {
        final card = Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: FoldedNote(back: back, child: _note(s, note)),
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
                color: s.accent,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: saving
                    ? null
                    : () => _open(_Part.note, note: note.key, text: note.text),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete $title',
                color: s.muted,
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
                        style: TextStyle(color: s.muted, fontSize: 16),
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
      _heading(s, 'Ideas you have practised'),
      if (memory.ideas.isEmpty)
        const Text(
          'No ideas yet. They appear here after you answer questions in a lesson.',
        )
      else
        IdeaFlock(ideas: memory.ideas, today: widget.now()),
    ],
  );

  Widget _helpers(Study s, LearnerMemory memory) {
    final here = panel?.part == _Part.helpers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: s.onAccent,
            activeTrackColor: s.accent,
            title: Text('Find notes that fit', style: s.title(21)),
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
          'When you send a message, small extra model calls look for notes that help with it. Your provider bills these to your key. Without them, your tutor can still search your notes by word. On the hosted trial this is always on and uses your trial budget.',
          style: TextStyle(color: s.muted, fontSize: 16),
        ),
        if (here && problem != null) ...[
          const SizedBox(height: 12),
          _notice(s, problem!),
        ],
      ],
    );
  }
}
