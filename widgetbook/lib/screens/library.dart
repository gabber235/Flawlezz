import 'package:learner_ui/library.dart';
import 'package:learner_ui/sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visual_kit/visual_kit.dart' show StagePalette;

enum LibraryFrame {
  filled,
  empty,
  loading,
  unavailable,
  reading,
  unreadable,
  adding,
  review,
  unsaved,
}

/// The learner's materials over a fixture that keeps changes until it is
/// rebuilt. Nothing can be saved, deleted or started in the unsaved frame.
class LibraryPreview extends StatefulWidget {
  const LibraryPreview(this.frame, {super.key, this.back});
  final LibraryFrame frame;
  final VoidCallback? back;

  @override
  State<LibraryPreview> createState() => _LibraryPreviewState();
}

class _LibraryPreviewState extends State<LibraryPreview> {
  static const _offline =
      'Couldn’t reach Flawlezz. Check your connection and try again.';
  static const _text = '''
# Measuring a forest

A forest ecologist rarely counts every tree. Instead they mark out small plots, measure everything inside them, and use those plots to describe the whole forest.

## Choosing plots

Plots are placed at random. If you only measure where walking is easy, you describe the paths and not the forest.

A common plot is a circle with a radius of 11.28 metres. Its area is 400 square metres, which is one twenty-fifth of a hectare.

## From a plot to a hectare

Count the trees in the plot and multiply by 25. Twelve trees in one plot suggest about 300 trees per hectare.

One plot can mislead you. Repeat the count in many plots, then look at both the average and how much the plots differ.

## Measuring a trunk

Measure the diameter at breast height, 1.3 metres above the ground. On a slope, stand on the uphill side.
''';

  static final _filled = <SavedSource>[
    for (final (index, (title, characters)) in const [
      ('Measuring a forest', 820),
      ('Sampling and confidence intervals, chapter 4', 31800),
      ('Lecture notes on soil and water', 9400),
      ('Tree species of the lowlands', 17200),
      ('Exam topics', 1300),
      ('How a sample average behaves when the sample grows', 5600),
    ].indexed)
      (
        id: 'source-$index',
        title: title,
        characters: characters,
        addedAt: DateTime(2026, 3, 9 - index),
      ),
  ];

  late List<SavedSource>? sources = switch (widget.frame) {
    LibraryFrame.empty => [],
    LibraryFrame.loading || LibraryFrame.unavailable => null,
    _ => _filled,
  };
  final texts = <String, String>{};

  Future<void> _reach() async {
    if (widget.frame == LibraryFrame.unsaved) {
      throw const LibraryFailure(_offline);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: learnerTheme(StagePalette.of(context)),
    home: LibraryStage(
      sources: sources,
      error: widget.frame == LibraryFrame.unavailable ? _offline : null,
      payment: 'Trial',
      open: switch (widget.frame) {
        LibraryFrame.reading || LibraryFrame.unreadable => _filled.first,
        _ => null,
      },
      draft: switch (widget.frame) {
        LibraryFrame.adding => (title: 'Measuring a forest', text: ''),
        LibraryFrame.review ||
        LibraryFrame.unsaved => (title: 'Measuring a forest', text: _text),
        _ => null,
      },
      back: widget.back ?? () {},
      retry: () => setState(() => sources = _filled),
      read: (source) async {
        if (widget.frame == LibraryFrame.unreadable) {
          throw const LibraryFailure(_offline);
        }
        return texts[source.id] ?? _text;
      },
      pick: () async => [
        () async =>
            const SourceFile(name: 'Measuring a forest.md', pages: [_text]),
      ],
      keep: (file, key) async {
        await _reach();
        final saved = (
          id: key,
          title: file.title,
          characters: file.pages.join().runes.length,
          addedAt: DateTime(2026, 3, 10),
        );
        texts[key] = file.pages.join('\n\n');
        setState(() => sources = [saved, ...?sources]);
        return saved;
      },
      save: (draft, key) async {
        await _reach();
        final saved = (
          id: key,
          title: draft.title,
          characters: draft.text.runes.length,
          addedAt: DateTime(2026, 3, 10),
        );
        texts[key] = draft.text;
        setState(() => sources = [saved, ...?sources]);
        return saved;
      },
      delete: (source) async {
        await _reach();
        setState(
          () => sources = [
            for (final row in sources ?? const <SavedSource>[])
              if (row.id != source.id) row,
          ],
        );
      },
      study: (_, _, _) async =>
          throw const LibraryFailure('Lessons don’t start in this preview.'),
    ),
  );
}
