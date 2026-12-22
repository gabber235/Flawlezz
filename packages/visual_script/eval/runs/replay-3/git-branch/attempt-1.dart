import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Feature branch and merge',
  steps: ['Main commits', 'Branch starts', 'Second commit', 'Merge'],
);

Scene frame(Frame f) {
  final s = f.step;
  final things = <Thing>[
    Node('m1', 'C1', sub: 'main', at: P(0, 0), tone: 'main'),
    Node('m2', 'C2', sub: 'main', at: P(1, 0), tone: 'main'),
    Node('m3', 'C3', sub: 'main', at: P(2, 0), tone: 'main'),
  ];
  final links = <Link>[
    Link('m1', 'm2', style: 'line'),
    Link('m2', 'm3', style: 'line'),
  ];

  if (s >= 1) {
    things.add(Node('f1', 'F1', sub: 'feature', at: P(2, 1.3), tone: 'accent'));
    links.add(Link('m2', 'f1', label: 'branch', style: 'line', tone: 'accent'));
  }
  if (s >= 2) {
    things.add(Node('f2', 'F2', sub: 'feature', at: P(3, 1.3), tone: 'accent'));
    links.add(Link('f1', 'f2', style: 'line', tone: 'accent'));
  }
  if (s >= 3) {
    things.add(Node('m4', 'M4', sub: 'merge', at: P(4, 0), tone: 'good'));
    links.add(Link('m3', 'm4', style: 'line', tone: 'good'));
    links.add(Link('f2', 'm4', label: 'merge', style: 'line', tone: 'good'));
  }

  final caption = [
    'Main has three commits in a row.',
    'A feature branch starts at C2, and its first commit is F1.',
    'A second commit, F2, extends the feature branch.',
    'Merging brings F2 back into main as the merge commit M4.',
  ][s];

  return Scene(
    caption: caption,
    parts: [
      Diagram(things: things, links: links),
    ],
    values: [
      Value('Commits on main', s >= 3 ? 4 : 3),
      Value('Feature commits', s >= 2 ? 2 : (s == 1 ? 1 : 0)),
    ],
  );
}