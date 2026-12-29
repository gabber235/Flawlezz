import 'package:learner_ui/memory.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

enum MemoryFrame { filled, empty, loading, unavailable, unsaved }

/// The learner's memory over a fixture that keeps changes until it is rebuilt.
class MemoryPreview extends StatefulWidget {
  const MemoryPreview(this.frame, {super.key, this.back});
  final MemoryFrame frame;
  final VoidCallback? back;

  @override
  State<MemoryPreview> createState() => _MemoryPreviewState();
}

class _MemoryPreviewState extends State<MemoryPreview> {
  static final _today = DateTime(2026, 3, 10, 14);
  static const _empty = LearnerMemory(notes: [], ideas: [], helpers: true);
  static final _filled = LearnerMemory(
    goal: 'Pass the statistics exam and read research papers with confidence',
    examDate: '2026-04-16',
    helpers: true,
    notes: const [
      (
        key: 'mistakes',
        text: 'Mixes up the spread of a sample and the spread of its average.',
      ),
      (key: 'plan', text: 'Confidence intervals next, then comparing groups.'),
      (key: 'studies', text: 'First year of forest ecology.'),
      (key: 'teaching: examples', text: 'Numbers first, the definition after.'),
      (key: 'teaching: length', text: 'Short answers, then a question.'),
    ],
    ideas: [
      for (final (name, strength, days) in [
        ('standard deviation', .74, -2),
        ('median and outliers', .86, 0),
        ('dot plots', .91, 1),
        ('sample averages', .94, 3),
        ('random samples', .9, 4),
        ('histograms', .97, 9),
        ('range', .95, 16),
        ('counting trees', .99, 40),
      ])
        (name: name, strength: strength, due: _today.add(Duration(days: days))),
    ],
  );

  late LearnerMemory? memory = switch (widget.frame) {
    MemoryFrame.filled || MemoryFrame.unsaved => _filled,
    MemoryFrame.empty => _empty,
    MemoryFrame.loading || MemoryFrame.unavailable => null,
  };

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: learnerTheme(StagePalette.of(context)),
    home: MemoryStage(
      memory: memory,
      error: widget.frame == MemoryFrame.unavailable
          ? 'Couldn’t reach Flawlezz. Check your connection and try again.'
          : null,
      now: () => _today,
      back: widget.back ?? () {},
      review: (_) => widget.back?.call(),
      retry: () => setState(() => memory = _filled),
      change: (change) async {
        if (widget.frame == MemoryFrame.unsaved) {
          return 'Couldn’t reach Flawlezz. Check your connection and try again.';
        }
        setState(() => memory = memory?.after(change));
        return null;
      },
    ),
  );
}
