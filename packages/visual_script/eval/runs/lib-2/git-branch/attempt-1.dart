import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Feature branch and merge',
  steps: ['Commits on main', 'Branch and first commit', 'Second feature commit', 'Merge into main'],
  look: 'studio',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final hasF1 = f.step >= 1;
  final hasF2 = f.step >= 2;
  final merged = f.step >= 3;

  final things = <Thing>[
    Node('c1', 'C1', sub: 'main', shape: 'round', at: P(0, 1), tone: 'main'),
    Node('c2', 'C2', sub: 'main', shape: 'round', at: P(2, 1), tone: 'main'),
    Node('c3', 'C3', sub: 'main', shape: 'round', at: P(4, 1), tone: 'main'),
    if (hasF1) Node('f1', 'F1', sub: 'feature', shape: 'round', at: P(5.5, 2.6), tone: hi(1)),
    if (hasF2) Node('f2', 'F2', sub: 'feature', shape: 'round', at: P(7.5, 2.6), tone: hi(2)),
    if (merged) Node('m', 'M', sub: 'merge', shape: 'round', at: P(9.5, 1), tone: hi(3) == 'accent' ? 'good' : 'main'),
  ];

  final links = <Link>[
    Link('c1', 'c2'),
    Link('c2', 'c3'),
    if (hasF1) Link('c3', 'f1', label: 'branch', bend: 0.2),
    if (hasF2) Link('f1', 'f2'),
    if (merged) Link('c3', 'm'),
    if (merged) Link('f2', 'm', label: 'merge', bend: -0.2),
  ];

  return Scene(
    caption: [
      'Commits on main form a straight line, each pointing to its parent.',
      'The feature branch starts at C3 and gets its first commit, F1.',
      'A second commit, F2, extends the feature branch; main has not moved.',
      'Merging brings the feature commits into main through a new merge commit, M.',
    ][f.step],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Branch', f.step >= 1 ? 'feature' : 'main'),
      Value('Feature commits', f.step >= 2 ? 2 : (f.step == 1 ? 1 : 0)),
      Value('Merged', merged ? 'yes' : 'no'),
    ],
  );
}