import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Merging a feature branch',
  steps: ['Commits on main', 'Branch off main', 'Two feature commits', 'Merge into main'],
  look: 'studio',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final showF1 = f.step >= 1;
  final showF2 = f.step >= 2;
  final showM = f.step >= 3;

  return Scene(
    caption: [
      'Commits on main form a straight line, each one built on the last.',
      'A feature branch starts at commit C. Its first commit, D, is added to the branch only.',
      'A second commit, E, extends the feature branch. Main has not moved.',
      'Merging creates a commit on main with two parents: C from main and E from the feature branch.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Node('a', 'A', at: P(0, 1), shape: 'round', tone: 'main'),
          Node('b', 'B', at: P(1, 1), shape: 'round', tone: 'main'),
          Node('c', 'C', at: P(2, 1), shape: 'round', tone: 'main'),
          if (showF1) Node('d', 'D', sub: 'feature', at: P(3, 2.2), shape: 'round', tone: hi(1)),
          if (showF2) Node('e', 'E', sub: 'feature', at: P(4, 2.2), shape: 'round', tone: hi(2)),
          if (showM) Node('m', 'M', sub: 'merge', at: P(5, 1), shape: 'round', tone: hi(3)),
        ],
        links: [
          Link('a', 'b'),
          Link('b', 'c'),
          if (showF1) Link('c', 'd', bend: 0.3),
          if (showF2) Link('d', 'e'),
          if (showM) Link('c', 'm'),
          if (showM) Link('e', 'm', bend: -0.3),
        ],
      ),
    ],
    values: [
      Value('Commits on main', showM ? 4 : 3),
      Value('Feature commits', [0, 1, 2, 2][f.step]),
    ],
  );
}