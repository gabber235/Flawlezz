import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Branching and merging',
  steps: ['Main', 'Branch', 'Commits', 'Merge'],
  inputs: [],
);

Scene frame(Frame f) {
  final s = f.step;
  return Scene(
    caption: [
      'Main already has three commits. Each commit points back to the one before it.',
      'A new branch called feature starts at the latest commit on main. It has no commits yet.',
      'Two commits are added on the feature branch. Main is unchanged.',
      'Merging creates a commit on main with two parents: the old main tip and the feature tip.',
    ][s],
    parts: [
      Sketch([
        // Main line
        Seg('ma', P(25, 70), P(50, 70), tone: 'main'),
        Seg('mb', P(50, 70), P(75, 70), tone: 'main'),
        if (s == 3) Seg('mc', P(75, 70), P(130, 70), tone: 'good'),
        Circle('m1', P(25, 70), 4, tone: 'main'),
        Circle('m2', P(50, 70), 4, tone: 'main'),
        Circle('m3', P(75, 70), 4, tone: 'main'),
        Label('l1', P(25, 82), 'C1'),
        Label('l2', P(50, 82), 'C2'),
        Label('l3', P(75, 82), 'C3'),
        Label('lb', P(25, 58), 'main', big: false),

        // Feature branch
        if (s == 1)
          Seg('fb', P(75, 70), P(95, 35), tone: 'other', dashed: true)
        else if (s >= 2)
          Seg('fb', P(75, 70), P(95, 35), tone: 'other'),
        if (s == 1) Label('fl', P(95, 22), 'feature', tone: 'other'),
        if (s >= 2) ...[
          Seg('fc', P(95, 35), P(115, 35), tone: 'other'),
          Circle('f1', P(95, 35), 4, tone: 'other'),
          Circle('f2', P(115, 35), 4, tone: 'other'),
          Label('lf1', P(95, 22), 'F1', tone: 'other'),
          Label('lf2', P(115, 22), 'F2', tone: 'other'),
        ],

        // Merge
        if (s == 3) ...[
          Seg('mf', P(115, 35), P(130, 70), tone: 'good'),
          Circle('mg', P(130, 70), 4, tone: 'good'),
          Label('lm', P(130, 82), 'M', tone: 'good'),
        ],
      ]),
    ],
    values: [
      Value('Main commits', s == 3 ? 4 : 3),
      Value('Feature commits', s >= 2 ? 2 : 0),
    ],
  );
}