import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Branching and merging',
  steps: ['Commits on main', 'Feature branch', 'Merge back'],
  inputs: [],
);

Scene frame(Frame f) {
  final s = f.step;
  final mainY = 30.0;
  final featY = 70.0;
  final mainEnd = s == 2 ? 130.0 : 78.0;

  final shapes = <Shape>[];

  // Main line and its commits, present in every step.
  shapes.add(Seg('main-line', P(12, mainY), P(mainEnd, mainY), tone: 'main'));
  shapes.add(Circle('m1', P(20, mainY), 4, tone: 'main'));
  shapes.add(Circle('m2', P(45, mainY), 4, tone: 'main'));
  shapes.add(Circle('m3', P(70, mainY), 4, tone: 'main'));
  shapes.add(Label('main-name', P(20, 18), 'main'));

  // Feature branch: two commits of its own, added from step 1 on.
  if (s >= 1) {
    shapes.add(Seg('branch-out', P(70, mainY), P(92, featY), tone: 'accent'));
    shapes.add(Seg('feat-line', P(92, featY), P(112, featY), tone: 'accent'));
    shapes.add(Circle('f1', P(92, featY), 4, tone: 'accent'));
    shapes.add(Circle('f2', P(112, featY), 4, tone: 'accent'));
    shapes.add(Label('feat-name', P(102, 84), 'feature'));
  }

  // Merge: the feature commits join main through a merge commit.
  if (s == 2) {
    shapes.add(Seg('merge-in', P(112, featY), P(130, mainY), tone: 'good', arrow: true));
    shapes.add(Circle('merge', P(130, mainY), 4, tone: 'good'));
    shapes.add(Label('merge-name', P(130, 18), 'merge'));
  }

  final captions = [
    'Work on main records a sequence of commits, each building on the one before.',
    'A feature branch starts at the latest commit on main, and its two commits sit on their own line.',
    'Merging brings the feature commits back into main through a merge commit.',
  ];

  return Scene(
    caption: captions[s],
    parts: [Sketch(shapes)],
    values: [
      Value('Main commits', s == 2 ? 4 : 3),
      Value('Feature commits', s >= 1 ? 2 : 0),
    ],
  );
}