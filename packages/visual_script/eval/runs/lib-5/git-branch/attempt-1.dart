import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Git branch and merge',
  steps: ['Commits on main', 'Branch off main', 'Two commits on feature', 'Merge back into main'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  String hi(int i) => s == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The main branch is a line of commits, each built on the one before.',
      'A feature branch starts from the latest commit on main.',
      'The feature branch gets two commits of its own; main stays unchanged.',
      'Merging joins the feature commits back into main as a new merge commit.',
    ][s],
    parts: [
      Diagram(
        things: [
          Node('c1', 'C1', at: P(0, 1), shape: 'round', sub: 'main', tone: 'muted'),
          Node('c2', 'C2', at: P(1.6, 1), shape: 'round', sub: 'main', tone: s == 1 ? 'accent' : 'main'),
          Node('c3', 'C3', at: P(3.2, 1), shape: 'round', sub: 'main', tone: s == 3 ? 'accent' : 'main'),
          if (s >= 1) Node('f1', 'F1', at: P(2.4, 2.6), shape: 'round', sub: 'feature', tone: hi(2)),
          if (s >= 2) Node('f2', 'F2', at: P(4.0, 2.6), shape: 'round', sub: 'feature', tone: hi(2)),
          if (s >= 3) Node('m', 'M', at: P(4.8, 1), shape: 'round', sub: 'merge', tone: 'good'),
        ],
        links: [
          Link('c1', 'c2', style: 'line'),
          Link('c2', 'c3', style: 'line'),
          if (s >= 1) Link('c2', 'f1', label: 'branch', bend: 0.3, tone: 'accent'),
          if (s >= 2) Link('f1', 'f2', style: 'line', tone: 'accent'),
          if (s >= 3) Link('f2', 'm', label: 'merge', bend: 0.3, tone: 'good'),
          if (s >= 3) Link('c3', 'm', style: 'line', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Commits on main', s >= 3 ? 4 : 3),
      Value('Feature commits', s >= 2 ? 2 : 0),
    ],
  );
}