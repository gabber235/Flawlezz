import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Git branch and merge',
  steps: ['Commits on main', 'Branch off main', 'Two feature commits', 'Merge into main'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';

  final things = <Thing>[
    Node('c1', 'C1', at: P(0, 1), tone: 'main'),
    Node('c2', 'C2', at: P(1.6, 1), tone: 'main'),
    Node('c3', 'C3', at: P(3.2, 1), tone: 'main'),
  ];
  final links = <Link>[
    Link('c1', 'c2', tone: 'muted'),
    Link('c2', 'c3', tone: 'muted'),
  ];

  if (s >= 1) {
    things.add(Node('br', 'feature', at: P(1.6, 2.6), tone: hi(1)));
    links.add(Link('c2', 'br', label: 'branch', style: 'dashed', tone: 'accent'));
  }
  if (s >= 2) {
    things.add(Node('f1', 'F1', at: P(2.4, 2.6), tone: hi(2)));
    things.add(Node('f2', 'F2', at: P(3.2, 2.6), tone: hi(2)));
    links.add(Link('br', 'f1', tone: 'muted'));
    links.add(Link('f1', 'f2', tone: 'muted'));
  }
  if (s == 3) {
    things.add(Node('m', 'C4', sub: 'merge', at: P(4.6, 1), tone: 'good'));
    links.add(Link('c3', 'm', tone: 'good'));
    links.add(Link('f2', 'm', label: 'merge', tone: 'good', bend: 0.2));
  }

  return Scene(
    caption: [
      'Main holds a series of commits, each one building on the last.',
      'A feature branch starts from the latest commit on main.',
      'The feature branch gets two commits of its own, separate from main.',
      'Merging brings the feature commits back into main as one new commit.',
    ][s],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Branch', s >= 1 ? 'feature' : 'main'),
      Value('Commits on main', s == 3 ? 4 : 3),
    ],
  );
}