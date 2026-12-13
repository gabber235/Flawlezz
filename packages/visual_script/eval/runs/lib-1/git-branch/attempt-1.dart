import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Merging a feature branch',
  steps: ['Commits on main', 'Feature branch', 'Merge into main'],
  look: 'studio',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final caption = [
    'Each commit on main records a snapshot of the project.',
    'A feature branch starts at C2 and gets two commits of its own.',
    'Merging joins the feature commits back into main with a merge commit.',
  ][f.step];
  final things = <Thing>[
    Node('c1', 'C1', at: P(0, 0), shape: 'round', tone: 'main'),
    Node('c2', 'C2', at: P(1, 0), shape: 'round', tone: 'main'),
    Node('c3', 'C3', at: P(2, 0), shape: 'round', tone: 'main'),
    if (f.step >= 1) Node('f1', 'F1', sub: 'feature', at: P(2.5, 1.4), shape: 'round', tone: hi(1)),
    if (f.step >= 1) Node('f2', 'F2', sub: 'feature', at: P(3.5, 1.4), shape: 'round', tone: hi(1)),
    if (f.step >= 2) Node('m4', 'M', sub: 'merge', at: P(4, 0), shape: 'round', tone: hi(2)),
  ];
  final links = <Link>[
    Link('c1', 'c2', style: 'line'),
    Link('c2', 'c3', style: 'line'),
    if (f.step >= 1) Link('c2', 'f1', style: 'dashed', label: 'branch', bend: 0.2),
    if (f.step >= 1) Link('f1', 'f2', style: 'line'),
    if (f.step >= 2) Link('c3', 'm4', style: 'line'),
    if (f.step >= 2) Link('f2', 'm4', style: 'arrow', label: 'merge', bend: -0.2),
  ];
  return Scene(
    caption: caption,
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Commits on main', [3, 3, 4][f.step]),
      Value('Feature commits', [0, 2, 2][f.step]),
    ],
  );
}