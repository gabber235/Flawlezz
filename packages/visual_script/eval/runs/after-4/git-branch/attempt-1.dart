import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Branch, commit, and merge',
  steps: [
    'Commits on main',
    'Create a feature branch',
    'First feature commit',
    'Second feature commit',
    'Merge back into main',
  ],
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  final caption = [
    'Main already holds three commits, each pointing back to its parent.',
    'The feature branch starts at the newest commit on main.',
    'The first commit on feature adds a commit on top of the branch.',
    'A second commit on feature goes on top of the first.',
    'The merge commit joins main and feature, so main now holds both lines of work.',
  ][s];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: <Thing>[
          Node('main', 'main', shape: 'pill', at: P(-1, 0), tone: 'muted'),
          Node('c1', 'C1', at: P(0, 0), tone: 'main'),
          Node('c2', 'C2', at: P(1, 0), tone: 'main'),
          Node('c3', 'C3', at: P(2, 0), tone: 'main'),
          if (s >= 1)
            Node('feat', 'feature', shape: 'pill', at: P(2, -1), tone: hi(1)),
          if (s >= 2) Node('f1', 'F1', at: P(3, 1), tone: hi(2)),
          if (s >= 3) Node('f2', 'F2', at: P(4, 1), tone: hi(3)),
          if (s >= 4)
            Node('m', 'M', sub: 'merge', at: P(5, 0), tone: 'good'),
        ],
        links: <Link>[
          Link('main', 'c1', style: 'dashed', tone: 'muted'),
          Link('c2', 'c1'),
          Link('c3', 'c2'),
          if (s >= 1) Link('feat', 'c3', style: 'dashed', label: 'starts at'),
          if (s >= 2) Link('f1', 'c3'),
          if (s >= 3) Link('f2', 'f1'),
          if (s >= 4) Link('m', 'c3'),
          if (s >= 4) Link('m', 'f2', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Commits on main', s >= 4 ? 4 : 3),
      Value('Feature commits', s >= 3 ? 2 : (s >= 2 ? 1 : 0)),
    ],
  );
}